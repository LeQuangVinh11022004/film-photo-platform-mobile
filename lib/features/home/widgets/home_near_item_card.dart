import 'package:film_photography_platform/core/localization/app_locale.dart';
import 'package:flutter/material.dart';
import 'package:toastification/toastification.dart';
import '../../../core/services/favorite_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/image_utils.dart';
import '../../booking/models/booking_item.dart';

class HomeNearItemCard extends StatefulWidget {
  final BookingItem item;
  final VoidCallback onTap;
  final VoidCallback onFavoriteChanged;

  const HomeNearItemCard({
    super.key,
    required this.item,
    required this.onTap,
    required this.onFavoriteChanged,
  });

  @override
  State<HomeNearItemCard> createState() => _HomeNearItemCardState();
}

class _HomeNearItemCardState extends State<HomeNearItemCard> {
  bool _isTogglingFavorite = false;

  String _formatPrice(double price) {
    return price.toInt().toString().replaceAllMapped(
          RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'),
          (Match m) => '${m[1]}.',
        );
  }

  Future<void> _handleToggleFavorite() async {
    if (_isTogglingFavorite) return;
    setState(() => _isTogglingFavorite = true);
    final result = await FavoriteService().toggleFavoriteSpace(
      widget.item,
    );
    if (!mounted) return;
    setState(() => _isTogglingFavorite = false);

    if (result.success) {
      widget.item.isFavorite = result.isFavorite;
      widget.onFavoriteChanged();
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
                  '${widget.item.name} đã thêm vào danh sách yêu thích.',
                  '${widget.item.name} added to favorites.',
                )
              : context.tr(
                  '${widget.item.name} đã xóa khỏi danh sách yêu thích.',
                  '${widget.item.name} removed from favorites.',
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

  @override
  Widget build(BuildContext context) {
    final item = widget.item;
    final canFavorite = item.category == BookingCategory.studio ||
        item.category == BookingCategory.darkroom;

    return GestureDetector(
      onTap: widget.onTap,
      child: Container(
        width: 230,
        margin: const EdgeInsets.only(right: 16),
        decoration: BoxDecoration(
          color: context.cardColor,
          borderRadius: BorderRadius.circular(20),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.05),
              blurRadius: 12,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Stack(
              children: [
                Hero(
                  tag: 'image_${item.id}',
                  child: SafeNetworkImage(
                    url: item.imageUrl,
                    height: 135,
                    width: double.infinity,
                    borderRadius:
                        const BorderRadius.vertical(top: Radius.circular(20)),
                  ),
                ),
                if (canFavorite)
                  Positioned(
                    top: 10,
                    right: 10,
                    child: ValueListenableBuilder<Set<String>>(
                      valueListenable: FavoriteService().favoriteSpaceIds,
                      builder: (context, _, _) {
                        final isFav = FavoriteService().isFavorite(
                          item.id,
                          category: item.category,
                        );
                        return GestureDetector(
                          onTap: _isTogglingFavorite
                              ? null
                              : _handleToggleFavorite,
                          child: Container(
                            width: 34,
                            height: 34,
                            decoration: BoxDecoration(
                              color: context.cardColor,
                              shape: BoxShape.circle,
                            ),
                            child: _isTogglingFavorite
                                ? const Padding(
                                    padding: EdgeInsets.all(9),
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: AppColors.primary,
                                    ),
                                  )
                                : Icon(
                                    isFav
                                        ? Icons.favorite
                                        : Icons.favorite_border,
                                    color: isFav
                                        ? Colors.red
                                        : context.textSecColor,
                                    size: 18,
                                  ),
                          ),
                        );
                      },
                    ),
                  ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.all(12.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Text(
                          item.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.bold,
                            color: context.textColor,
                          ),
                        ),
                      ),
                      Row(
                        children: [
                          const Icon(
                            Icons.star_rounded,
                            color: Colors.amber,
                            size: 16,
                          ),
                          const SizedBox(width: 2),
                          Text(
                            item.ratingLabel,
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                              color: context.textColor,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    item.location,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12,
                      color: context.textSecColor,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    context.tr(
                      '${_formatPrice(item.pricePerHour)}đ / giờ',
                      '${_formatPrice(item.pricePerHour)}đ / hr',
                    ),
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                      color: AppColors.primary,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
