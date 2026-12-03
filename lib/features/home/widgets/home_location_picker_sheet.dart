import 'dart:math' as math;
import 'package:film_photography_platform/core/localization/app_locale.dart';
import 'package:flutter/material.dart';
import '../../../core/theme/app_colors.dart';

String localizeHomeLocation(BuildContext context, String location) {
  switch (location) {
    case 'Hồ Chí Minh, Việt Nam':
      return context.tr('Hồ Chí Minh, Việt Nam', 'Ho Chi Minh City, Vietnam');
    case 'Hà Nội, Việt Nam':
      return context.tr('Hà Nội, Việt Nam', 'Hanoi, Vietnam');
    case 'Đà Nẵng, Việt Nam':
      return context.tr('Đà Nẵng, Việt Nam', 'Da Nang, Vietnam');
    case 'Cần Thơ, Việt Nam':
      return context.tr('Cần Thơ, Việt Nam', 'Can Tho, Vietnam');
    default:
      return location;
  }
}

Future<void> showHomeLocationPickerSheet({
  required BuildContext context,
  required List<String> locations,
  required String currentLocation,
  required ValueChanged<String> onLocationSelected,
}) {
  return showModalBottomSheet(
    context: context,
    isScrollControlled: true,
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
          maxHeight: MediaQuery.sizeOf(sheetCtx).height * 0.75,
        ),
        child: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(24, 24, 24, 24 + bottomInset),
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
              Text(
                sheetCtx.tr(
                  'Chọn Tỉnh / Thành Phố',
                  'Select Province / City',
                ),
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: sheetCtx.textColor,
                ),
              ),
              const SizedBox(height: 16),
              ...locations.map(
                (loc) => ListTile(
                  leading: Icon(
                    Icons.location_on_rounded,
                    color: currentLocation == loc
                        ? AppColors.primary
                        : sheetCtx.textSecColor,
                  ),
                  title: Text(
                    localizeHomeLocation(sheetCtx, loc),
                    style: TextStyle(
                      fontWeight: currentLocation == loc
                          ? FontWeight.bold
                          : FontWeight.normal,
                      color: currentLocation == loc
                          ? AppColors.primary
                          : sheetCtx.textColor,
                    ),
                  ),
                  trailing: currentLocation == loc
                      ? const Icon(
                          Icons.check_circle_rounded,
                          color: AppColors.primary,
                        )
                      : null,
                  onTap: () {
                    onLocationSelected(loc);
                    Navigator.pop(sheetCtx);
                  },
                ),
              ),
            ],
          ),
        ),
      );
    },
  );
}
