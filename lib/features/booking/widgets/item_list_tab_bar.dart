import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:film_photography_platform/core/localization/app_locale.dart';
import '../../../core/theme/app_colors.dart';
import '../../home/widgets/home_location_picker_sheet.dart';
import 'item_list_sort_sheet.dart';

class ItemListTabBar extends StatelessWidget implements PreferredSizeWidget {
  final TabController tabController;
  final int studioCount;
  final int darkroomCount;
  final int equipmentCount;

  const ItemListTabBar({
    super.key,
    required this.tabController,
    required this.studioCount,
    required this.darkroomCount,
    required this.equipmentCount,
  });

  @override
  Size get preferredSize => const Size.fromHeight(58);

  @override
  Widget build(BuildContext context) {
    final tabs = [
      (
        icon: Icons.camera_alt_outlined,
        label: context.tr('Studio', 'Studios'),
      ),
      (
        icon: Icons.wb_twilight_rounded,
        label: context.tr('Phòng Tối', 'Darkrooms'),
      ),
      (
        icon: Icons.photo_camera_back_outlined,
        label: context.tr('Thiết Bị', 'Equipment'),
      ),
    ];

    return AnimatedBuilder(
      animation: tabController,
      builder: (context, _) {
        final activeIndex = tabController.index;

        return Container(
          margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          padding: const EdgeInsets.all(4),
          decoration: BoxDecoration(
            color: context.inputColor,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: context.borderColor),
          ),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final totalWidth = constraints.maxWidth;
              final activeWidth = totalWidth * 0.5;
              final inactiveWidth = totalWidth * 0.25;

              return Row(
                children: List.generate(tabs.length, (index) {
                  final tab = tabs[index];
                  final isActive = index == activeIndex;

                  return Tooltip(
                    message: tab.label,
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () {
                        if (tabController.index != index) {
                          tabController.animateTo(index);
                        }
                      },
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 240),
                        curve: Curves.easeOutCubic,
                        width: isActive ? activeWidth : inactiveWidth,
                        height: 40,
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        decoration: BoxDecoration(
                          gradient: isActive ? AppColors.primaryGradient : null,
                          borderRadius: BorderRadius.circular(12),
                          boxShadow: isActive
                              ? [
                                  BoxShadow(
                                    color:
                                        AppColors.primary.withValues(alpha: 0.25),
                                    blurRadius: 8,
                                    offset: const Offset(0, 2),
                                  ),
                                ]
                              : null,
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              tab.icon,
                              size: isActive ? 18 : 20,
                              color:
                                  isActive ? Colors.white : context.textSecColor,
                            ),
                            if (isActive) ...[
                              const SizedBox(width: 6),
                              Flexible(
                                child: Text(
                                  tab.label,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: GoogleFonts.inter(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 13,
                                    color: Colors.white,
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  );
                }),
              );
            },
          ),
        );
      },
    );
  }
}

class ItemListFilterHeader extends StatelessWidget {
  final TextEditingController searchController;
  final String searchQuery;
  final DateTime? selectedFromDate;
  final DateTime? selectedToDate;
  final String? selectedLocation;
  final ItemListSortOption sortOption;
  final ValueChanged<String> onSearchChanged;
  final VoidCallback onClearSearch;
  final VoidCallback onPickDateRange;
  final VoidCallback onClearDateRange;
  final VoidCallback onPickLocation;
  final VoidCallback onClearLocation;
  final VoidCallback onOpenSort;
  final VoidCallback onClearSort;

  const ItemListFilterHeader({
    super.key,
    required this.searchController,
    required this.searchQuery,
    required this.selectedFromDate,
    required this.selectedToDate,
    required this.selectedLocation,
    required this.sortOption,
    required this.onSearchChanged,
    required this.onClearSearch,
    required this.onPickDateRange,
    required this.onClearDateRange,
    required this.onPickLocation,
    required this.onClearLocation,
    required this.onOpenSort,
    required this.onClearSort,
  });

  Widget _buildFilterPill({
    required BuildContext context,
    required IconData icon,
    required String label,
    required bool isActive,
    required VoidCallback onTap,
    VoidCallback? onClear,
  }) {
    final activeBg = context.isDark
        ? AppColors.primaryDark.withValues(alpha: 0.28)
        : AppColors.primarySoft;

    return Material(
      color: isActive ? activeBg : context.inputColor,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          height: 36,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: isActive ? AppColors.primary : context.borderColor,
              width: 1,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                icon,
                size: 16,
                color: isActive ? AppColors.primary : context.textSecColor,
              ),
              const SizedBox(width: 6),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 160),
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.inter(
                    fontSize: 12.5,
                    fontWeight: isActive ? FontWeight.w700 : FontWeight.w600,
                    color: isActive ? AppColors.primary : context.textColor,
                  ),
                ),
              ),
              if (isActive && onClear != null) ...[
                const SizedBox(width: 6),
                GestureDetector(
                  onTap: onClear,
                  child: const Icon(
                    Icons.close_rounded,
                    size: 15,
                    color: AppColors.primary,
                  ),
                ),
              ] else ...[
                const SizedBox(width: 2),
                Icon(
                  Icons.keyboard_arrow_down_rounded,
                  size: 16,
                  color: isActive ? AppColors.primary : context.textSecColor,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  String _shortLocationLabel(BuildContext context, String location) {
    final localized = localizeHomeLocation(context, location);
    return localized.split(',').first.trim();
  }

  @override
  Widget build(BuildContext context) {
    final hasSort = sortOption != ItemListSortOption.none;
    final hasDate = selectedFromDate != null && selectedToDate != null;
    final hasLocation =
        selectedLocation != null && selectedLocation!.trim().isNotEmpty;

    return Container(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
      decoration: BoxDecoration(
        color: context.cardColor,
        border: Border(
          bottom: BorderSide(color: context.borderColor, width: 1),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Row 1: Search bar + Sort button
          Row(
            children: [
              Expanded(
                child: Container(
                  height: 46,
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  decoration: BoxDecoration(
                    color: context.inputColor,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: context.borderColor),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.search_rounded,
                        size: 20,
                        color: context.textSecColor,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: TextField(
                          controller: searchController,
                          style: GoogleFonts.inter(
                            fontSize: 13.5,
                            color: context.textColor,
                          ),
                          onChanged: onSearchChanged,
                          decoration: InputDecoration.collapsed(
                            hintText: context.tr(
                              'Tìm kiếm tên, địa chỉ...',
                              'Search by name, address...',
                            ),
                            hintStyle: GoogleFonts.inter(
                              fontSize: 13.5,
                              color: AppColors.textHint,
                            ),
                          ),
                        ),
                      ),
                      if (searchQuery.isNotEmpty) ...[
                        const SizedBox(width: 6),
                        GestureDetector(
                          onTap: onClearSearch,
                          child: Icon(
                            Icons.cancel_rounded,
                            size: 18,
                            color: context.textSecColor,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Tooltip(
                message: context.tr('Sắp xếp', 'Sort'),
                child: Material(
                  color: hasSort ? AppColors.primary : context.inputColor,
                  borderRadius: BorderRadius.circular(14),
                  child: InkWell(
                    onTap: onOpenSort,
                    borderRadius: BorderRadius.circular(14),
                    child: Container(
                      width: 46,
                      height: 46,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color:
                              hasSort ? AppColors.primary : context.borderColor,
                        ),
                      ),
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          Icon(
                            Icons.swap_vert_rounded,
                            size: 22,
                            color: hasSort ? Colors.white : context.textColor,
                          ),
                          if (hasSort)
                            Positioned(
                              top: 8,
                              right: 8,
                              child: Container(
                                width: 7,
                                height: 7,
                                decoration: const BoxDecoration(
                                  color: Colors.amberAccent,
                                  shape: BoxShape.circle,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          // Row 2: Location, Date range, and active Sort chips
          SizedBox(
            height: 36,
            child: ListView(
              scrollDirection: Axis.horizontal,
              physics: const BouncingScrollPhysics(),
              children: [
                _buildFilterPill(
                  context: context,
                  icon: Icons.location_on_outlined,
                  label: hasLocation
                      ? _shortLocationLabel(context, selectedLocation!)
                      : context.tr('Khu vực', 'Location'),
                  isActive: hasLocation,
                  onTap: onPickLocation,
                  onClear: hasLocation ? onClearLocation : null,
                ),
                const SizedBox(width: 8),
                _buildFilterPill(
                  context: context,
                  icon: Icons.calendar_month_outlined,
                  label: hasDate
                      ? '${DateFormat('dd/MM').format(selectedFromDate!)} - ${DateFormat('dd/MM').format(selectedToDate!)}'
                      : context.tr('Chọn ngày', 'Select dates'),
                  isActive: hasDate,
                  onTap: onPickDateRange,
                  onClear: hasDate ? onClearDateRange : null,
                ),
                if (hasSort) ...[
                  const SizedBox(width: 8),
                  _buildFilterPill(
                    context: context,
                    icon: Icons.swap_vert_rounded,
                    label: sortOption.label(context),
                    isActive: true,
                    onTap: onOpenSort,
                    onClear: onClearSort,
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
