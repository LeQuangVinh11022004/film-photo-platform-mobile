import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:toastification/toastification.dart';
import 'package:film_photography_platform/core/localization/app_locale.dart';
import '../../../core/services/favorite_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/image_utils.dart';
import '../models/booking_item.dart';

class ItemListCard extends StatefulWidget {
  final BookingItem item;
  final VoidCallback onTap;

  const ItemListCard({
    super.key,
    required this.item,
    required this.onTap,
  });

  @override
  State<ItemListCard> createState() => _ItemListCardState();
}

class _ItemListCardState extends State<ItemListCard> {
  bool _isTogglingFavorite = false;

  Future<void> _handleToggleFavorite() async {
    if (_isTogglingFavorite) return;
    setState(() => _isTogglingFavorite = true);
    final result = await FavoriteService().toggleFavoriteSpace(widget.item);
    if (!mounted) return;
    setState(() => _isTogglingFavorite = false);

    if (result.success) {
      widget.item.isFavorite = result.isFavorite;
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
    context.isEnglish;
    final item = widget.item;
    final canFavorite = item.category == BookingCategory.studio ||
        item.category == BookingCategory.darkroom;

    return GestureDetector(
      onTap: widget.onTap,
      child: Container(
        margin: const EdgeInsets.only(bottom: 16),
        decoration: BoxDecoration(
          color: context.cardColor,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: context.borderColor, width: 1),
          boxShadow: [
            BoxShadow(
              color:
                  Colors.black.withValues(alpha: context.isDark ? 0.2 : 0.04),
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
                SafeNetworkImage(
                  url: item.imageUrl,
                  height: 180,
                  width: double.infinity,
                  fit: BoxFit.cover,
                  borderRadius:
                      const BorderRadius.vertical(top: Radius.circular(20)),
                ),
                Positioned(
                  top: 12,
                  left: 12,
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                    decoration: BoxDecoration(
                      color: AppColors.textPrimary.withValues(alpha: 0.75),
                      borderRadius: BorderRadius.circular(10),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.15),
                          blurRadius: 6,
                          offset: const Offset(0, 2),
                        ),
                      ],
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          item.category == BookingCategory.darkroom
                              ? Icons.science_outlined
                              : item.category == BookingCategory.equipment
                                  ? Icons.precision_manufacturing_rounded
                                  : Icons.photo_camera_rounded,
                          color: Colors.white,
                          size: 13,
                        ),
                        const SizedBox(width: 5),
                        Text(
                          item.category == BookingCategory.darkroom
                              ? context.tr('Phòng Tối', 'Darkroom')
                              : item.category == BookingCategory.equipment
                                  ? context.tr('Thiết Bị', 'Equipment')
                                  : context.tr('Studio', 'Studio'),
                          style: GoogleFonts.inter(
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                            color: Colors.white,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                Positioned(
                  top: 12,
                  right: 12,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: context.cardColor.withValues(alpha: 0.92),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: context.borderColor.withValues(alpha: 0.6),
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.1),
                              blurRadius: 6,
                              offset: const Offset(0, 2),
                            ),
                          ],
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.star_rounded,
                              color: Colors.amber,
                              size: 16,
                            ),
                            const SizedBox(width: 3),
                            Text(
                              item.ratingLabel,
                              style: GoogleFonts.inter(
                                fontWeight: FontWeight.bold,
                                fontSize: 12,
                                color: context.textColor,
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (canFavorite) ...[
                        const SizedBox(width: 8),
                        ValueListenableBuilder<Set<String>>(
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
                                width: 32,
                                height: 32,
                                decoration: BoxDecoration(
                                  color: context.cardColor.withValues(
                                    alpha: 0.92,
                                  ),
                                  shape: BoxShape.circle,
                                  boxShadow: [
                                    BoxShadow(
                                      color:
                                          Colors.black.withValues(alpha: 0.1),
                                      blurRadius: 6,
                                      offset: const Offset(0, 2),
                                    ),
                                  ],
                                ),
                                child: _isTogglingFavorite
                                    ? const Padding(
                                        padding: EdgeInsets.all(8),
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                          color: AppColors.primary,
                                        ),
                                      )
                                    : Icon(
                                        isFav
                                            ? Icons.favorite_rounded
                                            : Icons.favorite_border_rounded,
                                        color: isFav
                                            ? Colors.red
                                            : context.textSecColor,
                                        size: 17,
                                      ),
                              ),
                            );
                          },
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item.name,
                    style: GoogleFonts.inter(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: context.textColor,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      Icon(
                        Icons.location_on_outlined,
                        size: 15,
                        color: context.textSecColor,
                      ),
                      const SizedBox(width: 4),
                      Expanded(
                        child: Text(
                          item.location,
                          style: GoogleFonts.inter(
                            fontSize: 13,
                            color: context.textSecColor,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                  if (item.amenities.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      children: item.amenities.take(3).map((a) {
                        return Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: context.inputColor,
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(
                              color: context.borderColor.withValues(alpha: 0.6),
                            ),
                          ),
                          child: Text(
                            a,
                            style: GoogleFonts.inter(
                              fontSize: 11,
                              fontWeight: FontWeight.w500,
                              color: context.textSecColor,
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                  ],
                  const SizedBox(height: 14),
                  Divider(height: 1, thickness: 1, color: context.dividerColor),
                  const SizedBox(height: 14),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            context.tr('Giá thuê từ', 'From'),
                            style: GoogleFonts.inter(
                              fontSize: 11,
                              color: context.textSecColor,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '${NumberFormat.currency(locale: 'vi', symbol: 'đ').format(item.pricePerHour)}/h',
                            style: GoogleFonts.inter(
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                              color: AppColors.primary,
                            ),
                          ),
                        ],
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 9,
                        ),
                        decoration: BoxDecoration(
                          gradient: AppColors.primaryGradient,
                          borderRadius: BorderRadius.circular(12),
                          boxShadow: [
                            BoxShadow(
                              color: AppColors.primary.withValues(alpha: 0.3),
                              blurRadius: 8,
                              offset: const Offset(0, 2),
                            ),
                          ],
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              context.tr('Xem chi tiết', 'View details'),
                              style: GoogleFonts.inter(
                                color: Colors.white,
                                fontWeight: FontWeight.bold,
                                fontSize: 12,
                              ),
                            ),
                            const SizedBox(width: 4),
                            const Icon(
                              Icons.arrow_forward_rounded,
                              color: Colors.white,
                              size: 14,
                            ),
                          ],
                        ),
                      ),
                    ],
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
