import 'package:carousel_slider/carousel_slider.dart';
import 'package:film_photography_platform/core/localization/app_locale.dart';
import 'package:flutter/material.dart';
import 'package:toastification/toastification.dart';
import '../../../core/services/favorite_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/image_utils.dart';
import '../../../core/widgets/fullscreen_image_viewer.dart';
import '../models/booking_item.dart';

class SpaceDetailSliverAppBar extends StatefulWidget {
  final BookingItem item;
  final List<String> allImages;
  final int currentImageIndex;
  final ValueChanged<int> onImageIndexChanged;
  final ValueChanged<bool> onFavoriteToggled;

  const SpaceDetailSliverAppBar({
    super.key,
    required this.item,
    required this.allImages,
    required this.currentImageIndex,
    required this.onImageIndexChanged,
    required this.onFavoriteToggled,
  });

  @override
  State<SpaceDetailSliverAppBar> createState() =>
      _SpaceDetailSliverAppBarState();
}

class _SpaceDetailSliverAppBarState extends State<SpaceDetailSliverAppBar> {
  final CarouselSliderController _carouselController =
      CarouselSliderController();
  bool _isTogglingFavorite = false;

  Future<void> _handleToggleFavorite() async {
    if (_isTogglingFavorite) return;
    setState(() => _isTogglingFavorite = true);
    final result = await FavoriteService().toggleFavoriteSpace(
      widget.item,
    );
    if (!mounted) return;
    setState(() => _isTogglingFavorite = false);

    if (result.success) {
      widget.onFavoriteToggled(result.isFavorite);
      toastification.show(
        context: context,
        type: result.isFavorite
            ? ToastificationType.success
            : ToastificationType.warning,
        style: ToastificationStyle.flatColored,
        title: Text(
          result.isFavorite
              ? context.tr('Đã lưu', 'Saved')
              : context.tr('Đã bỏ lưu', 'Removed'),
        ),
        description: Text(
          result.isFavorite
              ? context.tr(
                  'Đã thêm vào danh sách yêu thích.',
                  'Added to favorites.',
                )
              : context.tr(
                  'Đã xóa khỏi danh sách yêu thích.',
                  'Removed from favorites.',
                ),
        ),
        alignment: Alignment.bottomCenter,
        autoCloseDuration: const Duration(seconds: 2),
        showProgressBar: false,
      );
    } else {
      toastification.show(
        context: context,
        type: ToastificationType.error,
        style: ToastificationStyle.flatColored,
        title: Text(
          context.tr(
            'Không thể cập nhật yêu thích',
            'Unable to update favorites',
          ),
        ),
        description: Text(
          result.message ??
              context.tr('Vui lòng thử lại sau.', 'Please try again later.'),
        ),
        alignment: Alignment.bottomCenter,
        autoCloseDuration: const Duration(seconds: 3),
        showProgressBar: false,
      );
    }
  }

  Future<void> _openFullscreenGallery(int initialIndex) async {
    if (widget.allImages.isEmpty) return;
    final safeInitial = initialIndex.clamp(0, widget.allImages.length - 1);
    final selectedIndex = await showFullscreenImageViewer(
      context: context,
      images: widget.allImages,
      initialIndex: safeInitial,
    );

    if (!mounted || selectedIndex == null) return;
    if (selectedIndex >= 0 &&
        selectedIndex < widget.allImages.length &&
        selectedIndex != widget.currentImageIndex) {
      widget.onImageIndexChanged(selectedIndex);
      if (widget.allImages.length > 1) {
        _carouselController.jumpToPage(selectedIndex);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final safeCurrentIndex = widget.allImages.isEmpty
        ? 0
        : widget.currentImageIndex.clamp(0, widget.allImages.length - 1);

    return SliverAppBar(
      expandedHeight: 370,
      pinned: true,
      stretch: true,
      backgroundColor: context.bgColor,
      surfaceTintColor: Colors.transparent,
      scrolledUnderElevation: 0,
      leading: Padding(
        padding: const EdgeInsets.all(8.0),
        child: Container(
          decoration: BoxDecoration(
            color: context.cardColor.withValues(alpha: 0.85),
            shape: BoxShape.circle,
          ),
          child: IconButton(
            icon: Icon(Icons.arrow_back, color: context.textColor),
            onPressed: () => Navigator.pop(context),
          ),
        ),
      ),
      actions: [
        if (widget.item.category == BookingCategory.studio ||
            widget.item.category == BookingCategory.darkroom)
          Padding(
            padding: const EdgeInsets.all(8.0),
            child: Container(
              decoration: BoxDecoration(
                color: context.cardColor.withValues(alpha: 0.85),
                shape: BoxShape.circle,
              ),
              child: IconButton(
                icon: _isTogglingFavorite
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: AppColors.primary,
                        ),
                      )
                    : ValueListenableBuilder<Set<String>>(
                        valueListenable: FavoriteService().favoriteSpaceIds,
                        builder: (context, _, _) {
                          final isFav = FavoriteService().isFavorite(
                            widget.item.id,
                            category: widget.item.category,
                          );
                          return Icon(
                            isFav
                                ? Icons.favorite_rounded
                                : Icons.favorite_border_rounded,
                            color: isFav ? Colors.red : context.textColor,
                          );
                        },
                      ),
                onPressed: _isTogglingFavorite ? null : _handleToggleFavorite,
              ),
            ),
          ),
      ],
      flexibleSpace: Stack(
        fit: StackFit.expand,
        children: [
          FlexibleSpaceBar(
            stretchModes: const [StretchMode.zoomBackground],
            background: Stack(
              fit: StackFit.expand,
              children: [
                CarouselSlider(
                  carouselController: _carouselController,
                  options: CarouselOptions(
                    height: double.infinity,
                    viewportFraction: 1.0,
                    initialPage: safeCurrentIndex,
                    enableInfiniteScroll: widget.allImages.length > 1,
                    onPageChanged: (index, reason) =>
                        widget.onImageIndexChanged(index),
                  ),
                  items: widget.allImages.asMap().entries.map((entry) {
                    final index = entry.key;
                    final img = entry.value;
                    return GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () => _openFullscreenGallery(index),
                      child: HeroMode(
                        enabled: index == safeCurrentIndex &&
                            widget.allImages.length == 1,
                        child: Hero(
                          tag: 'image_${widget.item.id}',
                          child: SafeNetworkImage(
                            url: img,
                            width: double.infinity,
                            fit: BoxFit.cover,
                          ),
                        ),
                      ),
                    );
                  }).toList(),
                ),
                // Bottom gradient for indicator legibility
                Positioned(
                  bottom: 0,
                  left: 0,
                  right: 0,
                  height: 96,
                  child: IgnorePointer(
                    child: Container(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.bottomCenter,
                          end: Alignment.topCenter,
                          colors: [
                            Colors.black.withValues(alpha: 0.55),
                            Colors.transparent,
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                // Pagination dots positioned clear of the bottom sheet curve
                if (widget.allImages.length > 1)
                  Positioned(
                    bottom: 44,
                    left: 0,
                    right: 0,
                    child: IgnorePointer(
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: widget.allImages.asMap().entries.map((entry) {
                          final bool isActive = safeCurrentIndex == entry.key;
                          return AnimatedContainer(
                            duration: const Duration(milliseconds: 220),
                            width: isActive ? 24.0 : 8.0,
                            height: 8.0,
                            margin: const EdgeInsets.symmetric(horizontal: 4.0),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(4),
                              color: isActive
                                  ? AppColors.primary
                                  : Colors.white.withValues(alpha: 0.65),
                            ),
                          );
                        }).toList(),
                      ),
                    ),
                  ),
                // Fullscreen expand pill
                if (widget.allImages.isNotEmpty)
                  Positioned(
                    bottom: 38,
                    right: 16,
                    child: Material(
                      color: Colors.black.withValues(alpha: 0.52),
                      borderRadius: BorderRadius.circular(20),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(20),
                        onTap: () => _openFullscreenGallery(safeCurrentIndex),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 6,
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(
                                Icons.fullscreen_rounded,
                                size: 16,
                                color: Colors.white,
                              ),
                              if (widget.allImages.length > 1) ...[
                                const SizedBox(width: 4),
                                Text(
                                  '${safeCurrentIndex + 1}/${widget.allImages.length}',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          // Rounded sheet transition anchored to the bottom of the SliverAppBar
          // so the content sliver below starts cleanly without negative offset overlap.
          Positioned(
            left: 0,
            right: 0,
            bottom: -1,
            child: IgnorePointer(
              child: Container(
                height: 24,
                decoration: BoxDecoration(
                  color: context.bgColor,
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(24),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
