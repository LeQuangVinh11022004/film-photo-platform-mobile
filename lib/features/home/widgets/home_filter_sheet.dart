import 'dart:math' as math;
import 'package:film_photography_platform/core/localization/app_locale.dart';
import 'package:flutter/material.dart';
import '../../../core/theme/app_colors.dart';

Future<void> showHomeFilterSheet({
  required BuildContext context,
  required double minPriceLimit,
  required double maxPriceLimit,
  required double initialMaxPrice,
  required double initialMinRating,
  required String initialSortBy,
  required int Function() getResultCount,
  required ValueChanged<double> onMaxPriceChanged,
  required ValueChanged<double> onMinRatingChanged,
  required ValueChanged<String> onSortByChanged,
  required VoidCallback onReset,
}) {
  double maxPriceFilter = initialMaxPrice;
  double minRatingFilter = initialMinRating;
  String sortBy = initialSortBy;

  return showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (sheetCtx) => StatefulBuilder(
      builder: (sheetCtx, setModalState) {
        Widget buildRatingChip(String label, double rating) {
          final isSelected = minRatingFilter == rating;
          return ChoiceChip(
            label: Text(label),
            selected: isSelected,
            selectedColor: AppColors.primary,
            backgroundColor: context.inputColor,
            labelStyle: TextStyle(
              color: isSelected ? context.cardColor : context.textColor,
              fontWeight: FontWeight.bold,
              fontSize: 12,
            ),
            onSelected: (selected) {
              if (selected) {
                setModalState(() => minRatingFilter = rating);
                onMinRatingChanged(rating);
              }
            },
          );
        }

        Widget buildSortChip(String label, String value) {
          final isSelected = sortBy == value;
          return ChoiceChip(
            label: Text(label),
            selected: isSelected,
            selectedColor: AppColors.primary,
            backgroundColor: context.inputColor,
            labelStyle: TextStyle(
              color: isSelected ? context.cardColor : context.textColor,
              fontWeight: FontWeight.bold,
              fontSize: 12,
            ),
            onSelected: (selected) {
              if (selected) {
                setModalState(() => sortBy = value);
                onSortByChanged(value);
              }
            },
          );
        }

        final formattedPrice = maxPriceFilter.toInt().toString().replaceAllMapped(
              RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'),
              (Match m) => '${m[1]}.',
            );

        final bottomInset = math.max(
          MediaQuery.paddingOf(sheetCtx).bottom,
          MediaQuery.viewPaddingOf(sheetCtx).bottom,
        );

        return ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(sheetCtx).height * 0.88,
          ),
          child: SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(24, 24, 24, 20 + bottomInset),
            child: Column(
            mainAxisSize: MainAxisSize.min,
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
              const SizedBox(height: 16),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    sheetCtx.tr(
                      'Bộ Lọc Tìm Kiếm Nâng Cao',
                      'Advanced Search Filters',
                    ),
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: context.textColor,
                    ),
                  ),
                  TextButton(
                    onPressed: () {
                      setModalState(() {
                        maxPriceFilter = maxPriceLimit;
                        minRatingFilter = 0.0;
                        sortBy = 'default';
                      });
                      onReset();
                    },
                    child: Text(
                      sheetCtx.tr('Đặt lại', 'Reset'),
                      style: const TextStyle(
                        color: Colors.redAccent,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Text(
                sheetCtx.tr(
                  'Giá tối đa: $formattedPriceđ / giờ',
                  'Max price: $formattedPriceđ / hr',
                ),
                style:
                    const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
              ),
              Slider(
                value: maxPriceFilter.clamp(minPriceLimit, maxPriceLimit),
                min: minPriceLimit,
                max: maxPriceLimit,
                divisions: 8,
                activeColor: AppColors.primary,
                label: '${maxPriceFilter.toInt()}đ',
                onChanged: (val) {
                  setModalState(() => maxPriceFilter = val);
                  onMaxPriceChanged(val);
                },
              ),
              const SizedBox(height: 14),
              Text(
                sheetCtx.tr('Đánh giá tối thiểu:', 'Minimum rating:'),
                style:
                    const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  buildRatingChip(sheetCtx.tr('Tất cả', 'All'), 0.0),
                  const SizedBox(width: 8),
                  buildRatingChip('4.5+ ⭐', 4.5),
                  const SizedBox(width: 8),
                  buildRatingChip('4.8+ ⭐', 4.8),
                ],
              ),
              const SizedBox(height: 16),
              Text(
                sheetCtx.tr('Sắp xếp theo:', 'Sort by:'),
                style:
                    const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  buildSortChip(
                    sheetCtx.tr('Mặc định', 'Default'),
                    'default',
                  ),
                  buildSortChip(
                    sheetCtx.tr('Giá thấp đến cao', 'Price: Low to High'),
                    'price_asc',
                  ),
                  buildSortChip(
                    sheetCtx.tr('Giá cao đến thấp', 'Price: High to Low'),
                    'price_desc',
                  ),
                  buildSortChip(
                    sheetCtx.tr('Đánh giá cao nhất', 'Highest Rated'),
                    'rating_desc',
                  ),
                ],
              ),
              const SizedBox(height: 24),
              ElevatedButton(
                onPressed: () => Navigator.pop(sheetCtx),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  minimumSize: const Size(double.infinity, 48),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                child: Text(
                  sheetCtx.tr(
                    'Áp Dụng (${getResultCount()} Kết quả)',
                    'Apply (${getResultCount()} Results)',
                  ),
                  style: TextStyle(
                    color: context.cardColor,
                    fontWeight: FontWeight.bold,
                    fontSize: 15,
                  ),
                ),
              ),
              const SizedBox(height: 8),
            ],
          ),
        ),
      );
      },
    ),
  );
}
