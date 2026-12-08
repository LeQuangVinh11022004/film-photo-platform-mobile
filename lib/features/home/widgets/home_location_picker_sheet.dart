import 'dart:math' as math;
import 'package:film_photography_platform/core/localization/app_locale.dart';
import 'package:flutter/material.dart';
import '../../../core/services/device_location_service.dart';
import '../../../core/theme/app_colors.dart';

String localizeHomeLocation(BuildContext context, String location) {
  switch (location) {
    case 'Hồ Chí Minh, Việt Nam':
      return context.tr('Hồ Chí Minh, Việt Nam', 'Ho Chi Minh City, Vietnam');
    case 'Hà Nội, Việt Nam':
      return context.tr('Hà Nội, Việt Nam', 'Hanoi, Vietnam');
    case 'Đà Nẵng, Việt Nam':
      return context.tr('Đà Nẵng, Việt Nam', 'Da Nang, Vietnam');
    case 'Hải Phòng, Việt Nam':
      return context.tr('Hải Phòng, Việt Nam', 'Hai Phong, Vietnam');
    case 'Cần Thơ, Việt Nam':
      return context.tr('Cần Thơ, Việt Nam', 'Can Tho, Vietnam');
    case 'Huế, Việt Nam':
      return context.tr('Huế, Việt Nam', 'Hue, Vietnam');
    default:
      if (context.isEnglish && location.endsWith(', Việt Nam')) {
        return location.replaceFirst(', Việt Nam', ', Vietnam');
      }
      return location;
  }
}

Future<void> showHomeLocationPickerSheet({
  required BuildContext context,
  required List<String> locations,
  required String currentLocation,
  required ValueChanged<String> onLocationSelected,
  Future<bool> Function()? onUseCurrentLocation,
}) {
  return showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (sheetCtx) => _HomeLocationPickerSheetBody(
      locations: locations,
      currentLocation: currentLocation,
      onLocationSelected: onLocationSelected,
      onUseCurrentLocation: onUseCurrentLocation,
    ),
  );
}

class _HomeLocationPickerSheetBody extends StatefulWidget {
  final List<String> locations;
  final String currentLocation;
  final ValueChanged<String> onLocationSelected;
  final Future<bool> Function()? onUseCurrentLocation;

  const _HomeLocationPickerSheetBody({
    required this.locations,
    required this.currentLocation,
    required this.onLocationSelected,
    this.onUseCurrentLocation,
  });

  @override
  State<_HomeLocationPickerSheetBody> createState() =>
      _HomeLocationPickerSheetBodyState();
}

class _HomeLocationPickerSheetBodyState
    extends State<_HomeLocationPickerSheetBody> {
  final TextEditingController _searchController = TextEditingController();
  String _query = '';
  bool _isDetecting = false;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  List<String> get _filteredLocations {
    if (_query.isEmpty) return widget.locations;
    final normalizedQuery =
        DeviceLocationService.stripVietnameseDiacritics(_query);
    return widget.locations.where((loc) {
      final normalizedLoc = DeviceLocationService.stripVietnameseDiacritics(loc);
      return normalizedLoc.contains(normalizedQuery);
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = math.max(
      MediaQuery.paddingOf(context).bottom,
      MediaQuery.viewPaddingOf(context).bottom,
    );
    final keyboardInset = MediaQuery.viewInsetsOf(context).bottom;
    final filtered = _filteredLocations;

    return Padding(
      padding: EdgeInsets.only(bottom: keyboardInset),
      child: SizedBox(
        height: MediaQuery.sizeOf(context).height * 0.78,
        child: Padding(
          padding: EdgeInsets.fromLTRB(24, 16, 24, 16 + bottomInset),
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
              const SizedBox(height: 16),
              Text(
                context.tr(
                  'Chọn Tỉnh / Thành Phố (34 tỉnh thành)',
                  'Select Province / City (34 provinces)',
                ),
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: context.textColor,
                ),
              ),
              const SizedBox(height: 12),
              if (widget.onUseCurrentLocation != null) ...[
                Material(
                  color: AppColors.primary.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(14),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(14),
                    onTap: _isDetecting
                        ? null
                        : () async {
                            setState(() => _isDetecting = true);
                            final ok = await widget.onUseCurrentLocation!();
                            if (!mounted) return;
                            setState(() => _isDetecting = false);
                            if (ok && context.mounted) {
                              Navigator.pop(context);
                            }
                          },
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 11,
                      ),
                      child: Row(
                        children: [
                          if (_isDetecting)
                            const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: AppColors.primary,
                              ),
                            )
                          else
                            const Icon(
                              Icons.my_location_rounded,
                              color: AppColors.primary,
                              size: 18,
                            ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              _isDetecting
                                  ? context.tr(
                                      'Đang xác định vị trí của bạn...',
                                      'Detecting your location...',
                                    )
                                  : context.tr(
                                      'Cho phép sử dụng vị trí thiết bị',
                                      'Use device current location',
                                    ),
                              style: const TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w700,
                                color: AppColors.primary,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
              ],
              TextField(
                controller: _searchController,
                onChanged: (val) => setState(() => _query = val.trim()),
                decoration: InputDecoration(
                  hintText: context.tr(
                    'Tìm tỉnh / thành phố...',
                    'Search province / city...',
                  ),
                  prefixIcon: Icon(
                    Icons.search_rounded,
                    color: context.textSecColor,
                    size: 20,
                  ),
                  suffixIcon: _query.isNotEmpty
                      ? IconButton(
                          icon: Icon(
                            Icons.close_rounded,
                            color: context.textSecColor,
                            size: 18,
                          ),
                          onPressed: () {
                            _searchController.clear();
                            setState(() => _query = '');
                          },
                        )
                      : null,
                  filled: true,
                  fillColor: context.inputColor,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 10,
                  ),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
              const SizedBox(height: 10),
              Expanded(
                child: filtered.isEmpty
                    ? Center(
                        child: Text(
                          context.tr(
                            'Không tìm thấy tỉnh / thành phố phù hợp',
                            'No matching province / city found',
                          ),
                          style: TextStyle(
                            fontSize: 13.5,
                            color: context.textSecColor,
                          ),
                        ),
                      )
                    : ListView.builder(
                        physics: const BouncingScrollPhysics(),
                        itemCount: filtered.length,
                        itemBuilder: (context, index) {
                          final loc = filtered[index];
                          final isSelected = widget.currentLocation == loc;
                          return ListTile(
                            contentPadding:
                                const EdgeInsets.symmetric(horizontal: 4),
                            leading: Icon(
                              Icons.location_on_rounded,
                              color: isSelected
                                  ? AppColors.primary
                                  : context.textSecColor,
                            ),
                            title: Text(
                              localizeHomeLocation(context, loc),
                              style: TextStyle(
                                fontWeight: isSelected
                                    ? FontWeight.bold
                                    : FontWeight.normal,
                                color: isSelected
                                    ? AppColors.primary
                                    : context.textColor,
                              ),
                            ),
                            trailing: isSelected
                                ? const Icon(
                                    Icons.check_circle_rounded,
                                    color: AppColors.primary,
                                  )
                                : null,
                            onTap: () {
                              widget.onLocationSelected(loc);
                              Navigator.pop(context);
                            },
                          );
                        },
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
