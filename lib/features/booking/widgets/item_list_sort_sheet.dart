import 'dart:math' as math;
import 'package:film_photography_platform/core/localization/app_locale.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../core/theme/app_colors.dart';

enum ItemListSortOption {
  none,
  nameAsc,
  nameDesc,
  priceAsc,
  priceDesc,
  ratingDesc,
  ratingAsc,
}

extension ItemListSortOptionLabel on ItemListSortOption {
  String label(BuildContext context) {
    switch (this) {
      case ItemListSortOption.none:
        return context.tr('Mặc định', 'Default');
      case ItemListSortOption.nameAsc:
        return context.tr('Tên: A → Z', 'Name: A → Z');
      case ItemListSortOption.nameDesc:
        return context.tr('Tên: Z → A', 'Name: Z → A');
      case ItemListSortOption.priceAsc:
        return context.tr('Giá thuê: Thấp → Cao', 'Price: Low → High');
      case ItemListSortOption.priceDesc:
        return context.tr('Giá thuê: Cao → Thấp', 'Price: High → Low');
      case ItemListSortOption.ratingDesc:
        return context.tr('Đánh giá: Cao → Thấp', 'Rating: High → Low');
      case ItemListSortOption.ratingAsc:
        return context.tr('Đánh giá: Thấp → Cao', 'Rating: Low → High');
    }
  }

  IconData get icon {
    switch (this) {
      case ItemListSortOption.none:
        return Icons.auto_awesome_outlined;
      case ItemListSortOption.nameAsc:
        return Icons.sort_by_alpha_rounded;
      case ItemListSortOption.nameDesc:
        return Icons.sort_by_alpha_rounded;
      case ItemListSortOption.priceAsc:
        return Icons.arrow_upward_rounded;
      case ItemListSortOption.priceDesc:
        return Icons.arrow_downward_rounded;
      case ItemListSortOption.ratingDesc:
        return Icons.star_rounded;
      case ItemListSortOption.ratingAsc:
        return Icons.star_outline_rounded;
    }
  }
}

Future<ItemListSortOption?> showItemListSortSheet({
  required BuildContext context,
  required ItemListSortOption currentSort,
}) {
  return showModalBottomSheet<ItemListSortOption>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: context.cardColor,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (sheetCtx) {
      final bottomInset = math.max(
        MediaQuery.paddingOf(sheetCtx).bottom,
        MediaQuery.viewPaddingOf(sheetCtx).bottom,
      );

      return ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(sheetCtx).height * 0.78,
        ),
        child: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(20, 16, 20, 20 + bottomInset),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: sheetCtx.borderColor,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    sheetCtx.tr('Sắp xếp theo', 'Sort by'),
                    style: GoogleFonts.inter(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: sheetCtx.textColor,
                    ),
                  ),
                  if (currentSort != ItemListSortOption.none)
                    TextButton(
                      onPressed: () =>
                          Navigator.pop(sheetCtx, ItemListSortOption.none),
                      child: Text(
                        sheetCtx.tr('Đặt lại', 'Reset'),
                        style: const TextStyle(
                          color: AppColors.primary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 8),
              ...ItemListSortOption.values.map((option) {
                final isSelected = option == currentSort;
                return Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Material(
                    color: isSelected
                        ? AppColors.primary.withValues(alpha: 0.1)
                        : Colors.transparent,
                    borderRadius: BorderRadius.circular(14),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(14),
                      onTap: () => Navigator.pop(sheetCtx, option),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 12,
                        ),
                        child: Row(
                          children: [
                            Icon(
                              option.icon,
                              size: 20,
                              color: isSelected
                                  ? AppColors.primary
                                  : sheetCtx.textSecColor,
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                option.label(sheetCtx),
                                style: GoogleFonts.inter(
                                  fontSize: 14,
                                  fontWeight: isSelected
                                      ? FontWeight.w700
                                      : FontWeight.w500,
                                  color: isSelected
                                      ? AppColors.primary
                                      : sheetCtx.textColor,
                                ),
                              ),
                            ),
                            if (isSelected)
                              const Icon(
                                Icons.check_circle_rounded,
                                size: 20,
                                color: AppColors.primary,
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),
                );
              }),
            ],
          ),
        ),
      );
    },
  );
}
