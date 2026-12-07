import 'package:film_photography_platform/core/localization/app_locale.dart';
import 'package:flutter/material.dart';
import '../../../core/services/favorite_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/image_utils.dart';
import '../../booking/models/booking_item.dart';
import '../../booking/services/booking_api_service.dart';

Future<void> showProfileSavedListSheet({
  required BuildContext context,
  required ValueChanged<BookingItem> onOpenItemDetail,
}) {
  return showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
    ),
    builder: (sheetContext) => _ProfileSavedListSheetContent(
      onOpenItemDetail: (item) {
        Navigator.pop(sheetContext);
        onOpenItemDetail(item);
      },
    ),
  );
}

class _ProfileSavedListSheetContent extends StatefulWidget {
  final ValueChanged<BookingItem> onOpenItemDetail;

  const _ProfileSavedListSheetContent({
    required this.onOpenItemDetail,
  });

  @override
  State<_ProfileSavedListSheetContent> createState() =>
      _ProfileSavedListSheetContentState();
}

class _ProfileSavedListSheetContentState
    extends State<_ProfileSavedListSheetContent> {
  static const int _pageSize = 20;
  final BookingApiService _bookingApiService = BookingApiService();
  final FavoriteService _favoriteService = FavoriteService();

  List<BookingItem> _favoriteItems = [];
  final Set<String> _removingKeys = {};
  int _selectedFilter = 0; // 0: All, 1: Studio, 2: Darkroom
  bool _isLoading = true;
  bool _isLoadingMore = false;
  bool _isClearingAll = false;
  bool _hasError = false;
  int _page = 1;
  int _totalStudios = 0;
  int _totalDarkrooms = 0;

  String _itemKey(BookingItem item) =>
      '${item.category.name}:${item.id.trim().toLowerCase()}';

  int get _loadedStudios =>
      _favoriteItems.where((e) => e.category == BookingCategory.studio).length;

  int get _loadedDarkrooms => _favoriteItems
      .where((e) => e.category == BookingCategory.darkroom)
      .length;

  bool get _hasMoreStudios => _loadedStudios < _totalStudios;
  bool get _hasMoreDarkrooms => _loadedDarkrooms < _totalDarkrooms;
  bool get _hasMore => _hasMoreStudios || _hasMoreDarkrooms;

  int get _totalItems => _totalStudios + _totalDarkrooms;

  List<BookingItem> get _visibleItems {
    if (_selectedFilter == 1) {
      return _favoriteItems
          .where((e) => e.category == BookingCategory.studio)
          .toList();
    }
    if (_selectedFilter == 2) {
      return _favoriteItems
          .where((e) => e.category == BookingCategory.darkroom)
          .toList();
    }
    return _favoriteItems;
  }

  @override
  void initState() {
    super.initState();
    _loadFavorites(reset: true);
  }

  Future<void> _loadFavorites({required bool reset}) async {
    if (reset) {
      setState(() {
        _isLoading = true;
        _hasError = false;
        _page = 1;
      });
    } else {
      if (_isLoadingMore || !_hasMore) return;
      setState(() => _isLoadingMore = true);
    }

    final targetPage = reset ? 1 : _page + 1;
    final fetchStudios = reset || _hasMoreStudios;
    final fetchDarkrooms = reset || _hasMoreDarkrooms;

    final results = await Future.wait([
      fetchStudios
          ? _favoriteService.getFavoriteStudios(
              page: targetPage,
              pageSize: _pageSize,
            )
          : Future.value(null),
      fetchDarkrooms
          ? _favoriteService.getFavoriteDarkrooms(
              page: targetPage,
              pageSize: _pageSize,
            )
          : Future.value(null),
    ]);

    if (!mounted) return;
    final studioPage = results[0] as dynamic;
    final darkroomPage = results[1] as dynamic;

    if (studioPage == null && darkroomPage == null) {
      setState(() {
        _isLoading = false;
        _isLoadingMore = false;
        if (reset) _hasError = true;
      });
      return;
    }

    final combinedEntries = <({DateTime? favoritedAt, BookingItem item})>[];
    if (studioPage != null) {
      for (final dto in studioPage.items) {
        combinedEntries.add((
          favoritedAt: dto.favoritedAt,
          item: dto.toBookingItem(),
        ));
      }
    }
    if (darkroomPage != null) {
      for (final dto in darkroomPage.items) {
        combinedEntries.add((
          favoritedAt: dto.favoritedAt,
          item: dto.toBookingItem(),
        ));
      }
    }

    combinedEntries.sort((a, b) {
      final aTime = a.favoritedAt;
      final bTime = b.favoritedAt;
      if (aTime != null && bTime != null) return bTime.compareTo(aTime);
      if (bTime != null) return 1;
      if (aTime != null) return -1;
      return 0;
    });

    final mapped = combinedEntries.map((e) => e.item).toList();
    final enriched = await _bookingApiService.enrichSpaceRatings(mapped);
    if (!mounted) return;

    setState(() {
      if (reset) {
        _favoriteItems = enriched;
        _totalStudios = studioPage != null
            ? (studioPage.totalCount > 0
                ? studioPage.totalCount as int
                : (studioPage.items.length as int))
            : 0;
        _totalDarkrooms = darkroomPage != null
            ? (darkroomPage.totalCount > 0
                ? darkroomPage.totalCount as int
                : (darkroomPage.items.length as int))
            : 0;
      } else {
        final existingKeys = _favoriteItems.map(_itemKey).toSet();
        final next =
            enriched.where((e) => !existingKeys.contains(_itemKey(e))).toList();
        _favoriteItems = [..._favoriteItems, ...next];
        if (studioPage != null && (studioPage.totalCount as int) > 0) {
          _totalStudios = studioPage.totalCount as int;
        }
        if (darkroomPage != null && (darkroomPage.totalCount as int) > 0) {
          _totalDarkrooms = darkroomPage.totalCount as int;
        }
      }
      _page = targetPage;
      _isLoading = false;
      _isLoadingMore = false;
      _hasError = false;
    });
  }

  Future<void> _removeFavorite(BookingItem item) async {
    final key = _itemKey(item);
    if (_removingKeys.contains(key) || _isClearingAll) return;
    setState(() => _removingKeys.add(key));

    final result = await _favoriteService.removeFavoriteSpace(item);
    if (!mounted) return;

    setState(() {
      _removingKeys.remove(key);
      if (result.success) {
        _favoriteItems =
            _favoriteItems.where((e) => _itemKey(e) != key).toList();
        if (item.category == BookingCategory.darkroom) {
          if (_totalDarkrooms > 0) _totalDarkrooms--;
        } else {
          if (_totalStudios > 0) _totalStudios--;
        }
      }
    });

    if (!result.success) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            result.message ??
                context.tr(
                  'Không thể xóa mục đã lưu khỏi danh sách yêu thích.',
                  'Unable to remove space from favorites.',
                ),
          ),
          backgroundColor: Colors.redAccent,
        ),
      );
    }
  }

  Future<void> _clearAllFavorites() async {
    final targets = List<BookingItem>.from(_visibleItems);
    if (_isClearingAll || targets.isEmpty) return;
    setState(() => _isClearingAll = true);

    final results = await Future.wait(
      targets.map(_favoriteService.removeFavoriteSpace),
    );
    if (!mounted) return;

    final removedKeys = <String>{};
    var removedStudios = 0;
    var removedDarkrooms = 0;
    for (var i = 0; i < targets.length; i++) {
      if (results[i].success) {
        removedKeys.add(_itemKey(targets[i]));
        if (targets[i].category == BookingCategory.darkroom) {
          removedDarkrooms++;
        } else {
          removedStudios++;
        }
      }
    }

    setState(() {
      _isClearingAll = false;
      _favoriteItems = _favoriteItems
          .where((e) => !removedKeys.contains(_itemKey(e)))
          .toList();
      _totalStudios = (_totalStudios - removedStudios).clamp(0, 1 << 30);
      _totalDarkrooms = (_totalDarkrooms - removedDarkrooms).clamp(0, 1 << 30);
    });

    if (removedKeys.length < targets.length) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            context.tr(
              'Một số không gian chưa thể xóa. Vui lòng thử lại.',
              'Some spaces could not be removed. Please try again.',
            ),
          ),
          backgroundColor: Colors.orange,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottomPadding = MediaQuery.viewPaddingOf(context).bottom;
    final visible = _visibleItems;
    final displayCount =
        _totalItems > _favoriteItems.length ? _totalItems : _favoriteItems.length;

    Widget buildFilterChip(int index, String label) {
      final selected = _selectedFilter == index;
      return ChoiceChip(
        label: Text(label),
        selected: selected,
        selectedColor: AppColors.primary,
        backgroundColor: context.inputColor,
        checkmarkColor: Colors.white,
        side: BorderSide.none,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        labelStyle: TextStyle(
          fontSize: 12.5,
          fontWeight: FontWeight.bold,
          color: selected ? Colors.white : context.textColor,
        ),
        onSelected: (val) {
          if (val) setState(() => _selectedFilter = index);
        },
      );
    }

    return Container(
      height: MediaQuery.of(context).size.height * 0.8,
      padding: EdgeInsets.fromLTRB(24, 24, 24, 20 + bottomPadding),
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
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: AppColors.primary.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(
                  Icons.favorite_rounded,
                  color: AppColors.primary,
                  size: 20,
                ),
              ),
              const SizedBox(width: 12),
              Flexible(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    context.tr('Không Gian Đã Lưu', 'Saved Spaces'),
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                      color: context.textColor,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: AppColors.primary,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  '$displayCount',
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                    fontSize: 12,
                  ),
                ),
              ),
              const Spacer(),
              IconButton(
                tooltip: context.tr('Tải lại', 'Reload'),
                onPressed: _isLoading ? null : () => _loadFavorites(reset: true),
                icon: const Icon(
                  Icons.refresh_rounded,
                  color: AppColors.primary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                buildFilterChip(0, context.tr('Tất cả', 'All')),
                const SizedBox(width: 8),
                buildFilterChip(1, '📸 Studio ($_loadedStudios)'),
                const SizedBox(width: 8),
                buildFilterChip(
                  2,
                  context.tr(
                    '🧪 Phòng tối ($_loadedDarkrooms)',
                    '🧪 Darkrooms ($_loadedDarkrooms)',
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Expanded(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator())
                : _hasError
                    ? Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(
                              context.tr(
                                'Không thể tải danh sách yêu thích.',
                                'Unable to load saved list.',
                              ),
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w600,
                                color: context.textColor,
                              ),
                            ),
                            const SizedBox(height: 12),
                            OutlinedButton.icon(
                              onPressed: () => _loadFavorites(reset: true),
                              icon: const Icon(Icons.refresh_rounded, size: 18),
                              label: Text(context.tr('Thử lại', 'Retry')),
                            ),
                          ],
                        ),
                      )
                    : visible.isEmpty
                        ? Center(
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Container(
                                  width: 88,
                                  height: 88,
                                  decoration: BoxDecoration(
                                    color: context.inputColor,
                                    shape: BoxShape.circle,
                                    border:
                                        Border.all(color: context.borderColor),
                                  ),
                                  child: const Icon(
                                    Icons.favorite_border_rounded,
                                    size: 40,
                                    color: AppColors.textHint,
                                  ),
                                ),
                                const SizedBox(height: 16),
                                Text(
                                  context.tr(
                                    'Chưa có Studio hoặc Phòng tối nào được lưu',
                                    'No saved Studios or Darkrooms yet',
                                  ),
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.bold,
                                    color: context.textColor,
                                  ),
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  context.tr(
                                    'Nhấn vào biểu tượng ♡ trên bất kỳ Studio hoặc Phòng tối nào để lưu lại.',
                                    'Tap the ♡ icon on any Studio or Darkroom to save it here.',
                                  ),
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    fontSize: 13,
                                    color: context.textSecColor,
                                    height: 1.5,
                                  ),
                                ),
                              ],
                            ),
                          )
                        : ListView.builder(
                            physics: const BouncingScrollPhysics(),
                            itemCount: visible.length + (_hasMore ? 1 : 0),
                            itemBuilder: (context, index) {
                              if (index >= visible.length) {
                                return Padding(
                                  padding:
                                      const EdgeInsets.symmetric(vertical: 8),
                                  child: Center(
                                    child: TextButton(
                                      onPressed: _isLoadingMore
                                          ? null
                                          : () => _loadFavorites(reset: false),
                                      child: _isLoadingMore
                                          ? const SizedBox(
                                              width: 18,
                                              height: 18,
                                              child: CircularProgressIndicator(
                                                strokeWidth: 2,
                                              ),
                                            )
                                          : Text(
                                              context.tr(
                                                'Tải thêm',
                                                'Load more',
                                              ),
                                            ),
                                    ),
                                  ),
                                );
                              }

                              final item = visible[index];
                              final isDarkroom =
                                  item.category == BookingCategory.darkroom;
                              final isRemoving =
                                  _removingKeys.contains(_itemKey(item));
                              return Container(
                                margin: const EdgeInsets.only(bottom: 12),
                                decoration: BoxDecoration(
                                  color: context.cardColor,
                                  borderRadius: BorderRadius.circular(16),
                                  border:
                                      Border.all(color: context.borderColor),
                                  boxShadow: [
                                    BoxShadow(
                                      color:
                                          Colors.black.withValues(alpha: 0.03),
                                      blurRadius: 8,
                                      offset: const Offset(0, 2),
                                    ),
                                  ],
                                ),
                                child: Material(
                                  color: Colors.transparent,
                                  borderRadius: BorderRadius.circular(16),
                                  child: InkWell(
                                    borderRadius: BorderRadius.circular(16),
                                    onTap: () => widget.onOpenItemDetail(item),
                                    child: Row(
                                      children: [
                                        ClipRRect(
                                          borderRadius: const BorderRadius.only(
                                            topLeft: Radius.circular(16),
                                            bottomLeft: Radius.circular(16),
                                          ),
                                          child: SafeNetworkImage(
                                            url: item.imageUrl,
                                            width: 90,
                                            height: 90,
                                            fit: BoxFit.cover,
                                          ),
                                        ),
                                        const SizedBox(width: 12),
                                        Expanded(
                                          child: Padding(
                                            padding: const EdgeInsets.symmetric(
                                              vertical: 12,
                                            ),
                                            child: Column(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.start,
                                              children: [
                                                Container(
                                                  padding: const EdgeInsets
                                                      .symmetric(
                                                    horizontal: 7,
                                                    vertical: 2,
                                                  ),
                                                  decoration: BoxDecoration(
                                                    color:
                                                        AppColors.primarySoft,
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                            6),
                                                  ),
                                                  child: Text(
                                                    isDarkroom
                                                        ? context.tr(
                                                            '🧪 Phòng tối',
                                                            '🧪 Darkroom',
                                                          )
                                                        : '📸 Studio',
                                                    style: const TextStyle(
                                                      fontSize: 10,
                                                      fontWeight:
                                                          FontWeight.bold,
                                                      color: AppColors.primary,
                                                    ),
                                                  ),
                                                ),
                                                const SizedBox(height: 4),
                                                Text(
                                                  item.name,
                                                  maxLines: 1,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                  style: TextStyle(
                                                    fontWeight: FontWeight.bold,
                                                    fontSize: 14,
                                                    color: context.textColor,
                                                  ),
                                                ),
                                                const SizedBox(height: 2),
                                                Row(
                                                  children: [
                                                    Icon(
                                                      Icons
                                                          .location_on_outlined,
                                                      size: 12,
                                                      color:
                                                          context.textSecColor,
                                                    ),
                                                    const SizedBox(width: 2),
                                                    Expanded(
                                                      child: Text(
                                                        item.location,
                                                        maxLines: 1,
                                                        overflow: TextOverflow
                                                            .ellipsis,
                                                        style: TextStyle(
                                                          fontSize: 12,
                                                          color: context
                                                              .textSecColor,
                                                        ),
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                                const SizedBox(height: 4),
                                                Row(
                                                  children: [
                                                    const Icon(
                                                      Icons.star_rounded,
                                                      color: Colors.amber,
                                                      size: 13,
                                                    ),
                                                    const SizedBox(width: 3),
                                                    Text(
                                                      item.ratingLabel,
                                                      style: TextStyle(
                                                        fontSize: 12,
                                                        fontWeight:
                                                            FontWeight.w600,
                                                        color:
                                                            context.textColor,
                                                      ),
                                                    ),
                                                    const SizedBox(width: 8),
                                                    Flexible(
                                                      child: Text(
                                                        '${(item.pricePerHour / 1000).toStringAsFixed(0)}k/h',
                                                        maxLines: 1,
                                                        overflow: TextOverflow
                                                            .ellipsis,
                                                        style: const TextStyle(
                                                          fontSize: 12,
                                                          fontWeight:
                                                              FontWeight.w700,
                                                          color:
                                                              AppColors.primary,
                                                        ),
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                              ],
                                            ),
                                          ),
                                        ),
                                        Padding(
                                          padding:
                                              const EdgeInsets.only(right: 10),
                                          child: GestureDetector(
                                            onTap: isRemoving
                                                ? null
                                                : () => _removeFavorite(item),
                                            child: Container(
                                              width: 34,
                                              height: 34,
                                              decoration: BoxDecoration(
                                                color: Colors.red
                                                    .withValues(alpha: 0.08),
                                                shape: BoxShape.circle,
                                              ),
                                              child: isRemoving
                                                  ? const Padding(
                                                      padding:
                                                          EdgeInsets.all(9),
                                                      child:
                                                          CircularProgressIndicator(
                                                        strokeWidth: 2,
                                                        color: Colors.red,
                                                      ),
                                                    )
                                                  : const Icon(
                                                      Icons.favorite_rounded,
                                                      color: Colors.red,
                                                      size: 18,
                                                    ),
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              );
                            },
                          ),
          ),
          if (!_isLoading && !_hasError && visible.isNotEmpty) ...[
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: _isClearingAll ? null : _clearAllFavorites,
                icon: _isClearingAll
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.red,
                        ),
                      )
                    : const Icon(Icons.delete_sweep_rounded, size: 18),
                label: Text(
                  _isClearingAll
                      ? context.tr('Đang xóa...', 'Removing...')
                      : context.tr(
                          'Xóa danh sách đang hiển thị',
                          'Clear displayed saved items',
                        ),
                ),
                style: OutlinedButton.styleFrom(
                  foregroundColor: Colors.red,
                  side: const BorderSide(color: Colors.red),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  minimumSize: const Size(0, 46),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
