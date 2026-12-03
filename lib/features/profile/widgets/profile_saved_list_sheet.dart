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
  final Set<String> _removingIds = {};
  bool _isLoading = true;
  bool _isLoadingMore = false;
  bool _isClearingAll = false;
  bool _hasError = false;
  int _page = 1;
  int _totalItems = 0;

  bool get _hasMore => _favoriteItems.length < _totalItems;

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
    final paged = await _favoriteService.getFavoriteStudios(
      page: targetPage,
      pageSize: _pageSize,
    );

    if (!mounted) return;
    if (paged == null) {
      setState(() {
        _isLoading = false;
        _isLoadingMore = false;
        if (reset) _hasError = true;
      });
      return;
    }

    final mapped = paged.items.map((e) => e.toBookingItem()).toList();
    final enriched = await _bookingApiService.enrichSpaceRatings(mapped);
    if (!mounted) return;

    setState(() {
      if (reset) {
        _favoriteItems = enriched;
      } else {
        final existingIds =
            _favoriteItems.map((e) => e.id.toLowerCase()).toSet();
        final next = enriched
            .where((e) => !existingIds.contains(e.id.toLowerCase()))
            .toList();
        _favoriteItems = [..._favoriteItems, ...next];
      }
      _page = targetPage;
      _totalItems =
          paged.totalCount > 0 ? paged.totalCount : _favoriteItems.length;
      _isLoading = false;
      _isLoadingMore = false;
      _hasError = false;
    });
  }

  Future<void> _removeFavorite(BookingItem item) async {
    if (_removingIds.contains(item.id) || _isClearingAll) return;
    setState(() => _removingIds.add(item.id));

    final result = await _favoriteService.removeFavoriteStudio(item.id);
    if (!mounted) return;

    setState(() {
      _removingIds.remove(item.id);
      if (result.success) {
        _favoriteItems =
            _favoriteItems.where((e) => e.id != item.id).toList();
        if (_totalItems > 0) _totalItems--;
      }
    });

    if (!result.success) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            result.message ??
                context.tr(
                  'Không thể xóa Studio khỏi danh sách yêu thích.',
                  'Unable to remove Studio from favorites.',
                ),
          ),
          backgroundColor: Colors.redAccent,
        ),
      );
    }
  }

  Future<void> _clearAllFavorites() async {
    if (_isClearingAll || _favoriteItems.isEmpty) return;
    setState(() => _isClearingAll = true);

    final targets = List<BookingItem>.from(_favoriteItems);
    final results = await Future.wait(
      targets.map((item) => _favoriteService.removeFavoriteStudio(item.id)),
    );
    if (!mounted) return;

    final failedIds = <String>{};
    for (var i = 0; i < targets.length; i++) {
      if (!results[i].success) {
        failedIds.add(targets[i].id);
      }
    }

    setState(() {
      _isClearingAll = false;
      _favoriteItems =
          _favoriteItems.where((e) => failedIds.contains(e.id)).toList();
      _totalItems = _favoriteItems.length;
    });

    if (failedIds.isNotEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            context.tr(
              'Một số Studio chưa thể xóa. Vui lòng thử lại.',
              'Some Studios could not be removed. Please try again.',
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
    final displayCount =
        _totalItems > _favoriteItems.length ? _totalItems : _favoriteItems.length;

    return Container(
      height: MediaQuery.of(context).size.height * 0.78,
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
                    context.tr('Studio Đã Lưu', 'Saved Studios'),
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
          const SizedBox(height: 20),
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
                    : _favoriteItems.isEmpty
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
                                    'Chưa có Studio nào được lưu',
                                    'No saved Studios yet',
                                  ),
                                  style: TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.bold,
                                    color: context.textColor,
                                  ),
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  context.tr(
                                    'Nhấn vào biểu tượng ♡ trên bất kỳ Studio nào để lưu lại.',
                                    'Tap the ♡ icon on any Studio to save it here.',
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
                            itemCount:
                                _favoriteItems.length + (_hasMore ? 1 : 0),
                            itemBuilder: (context, index) {
                              if (index >= _favoriteItems.length) {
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

                              final item = _favoriteItems[index];
                              final isRemoving = _removingIds.contains(item.id);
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
                                                  child: const Text(
                                                    '📸 Studio',
                                                    style: TextStyle(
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
          if (!_isLoading && !_hasError && _favoriteItems.isNotEmpty) ...[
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
                          'Xóa tất cả danh sách đã lưu',
                          'Clear all saved items',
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
