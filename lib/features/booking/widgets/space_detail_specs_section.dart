import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:film_photography_platform/core/localization/app_locale.dart';
import '../../../core/theme/app_colors.dart';
import '../models/booking_api_models.dart';
import '../models/booking_item.dart';
import '../services/nominatim_geocoding_service.dart';
import 'space_detail_location_map_section.dart';

class SpaceDetailSpecsSection extends StatelessWidget {
  final BookingItem item;
  final VoidCallback? onLocationTap;

  const SpaceDetailSpecsSection({
    super.key,
    required this.item,
    this.onLocationTap,
  });

  String _formatPrice(double price) {
    return price.toInt().toString().replaceAllMapped(
          RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'),
          (Match m) => '${m[1]}.',
        );
  }

  void _handleLocationTap() {
    if (onLocationTap != null) {
      onLocationTap!();
      return;
    }
    NominatimGeocodingService.openAddressInMapsApp(item.location);
  }

  @override
  Widget build(BuildContext context) {
    final Map<String, String> schedule = item.operatingHoursSchedule.isNotEmpty
        ? item.operatingHoursSchedule
        : ResourceDetailDTO.parseOperatingHoursSchedule(item.operatingHours);

    final bool hasOperatingHours =
        schedule.isNotEmpty || item.operatingHours.trim().isNotEmpty;

    final bool isDarkroom = item.category == BookingCategory.darkroom;
    final List<String> extraFeatureChips = [
      if (item.hasElevator) context.tr('Có thang máy', 'Elevator'),
      if (!isDarkroom && item.hasNaturalLight)
        context.tr('Ánh sáng tự nhiên', 'Natural light'),
      if (!isDarkroom && item.hasBlackoutCurtains)
        context.tr('Rèm chắn sáng', 'Blackout curtains'),
      if (!isDarkroom && item.hasMakeupRoom)
        context.tr('Phòng Makeup', 'Makeup room'),
      if (!isDarkroom && item.hasThreePhasePower)
        context.tr('Điện 3 pha', '3-phase power'),
      if (isDarkroom && item.isTotalLightTight)
        context.tr('Kín sáng 100%', '100% light-tight'),
      if (isDarkroom && item.hasTempControlledWater)
        context.tr('Nước kiểm soát nhiệt', 'Temp-controlled water'),
    ];

    final List<Widget> specRows = [
      if (item.lengthM > 0 && item.widthM > 0)
        _SpecRow(
          icon: Icons.straighten_rounded,
          label: context.tr('Kích thước', 'Dimensions'),
          value: context.tr(
            '${item.lengthM}m × ${item.widthM}m (Trần cao ${item.heightM}m)',
            '${item.lengthM}m × ${item.widthM}m (Ceiling ${item.heightM}m)',
          ),
        ),
      if (item.floorNumber != null)
        _SpecRow(
          icon: Icons.apartment_rounded,
          label: context.tr('Vị trí tầng', 'Floor'),
          value: context.tr(
            'Tầng ${item.floorNumber}${item.hasElevator ? " • Có thang máy" : ""}',
            'Floor ${item.floorNumber}${item.hasElevator ? " • Elevator available" : ""}',
          ),
        ),
      if (item.dailyRate > 0)
        _SpecRow(
          icon: Icons.wb_sunny_outlined,
          label: context.tr('Giá thuê theo ngày (8 giờ)', 'Daily rate (8 hours)'),
          value: '${_formatPrice(item.dailyRate)}đ',
        ),
      if (item.minBookingHours > 1)
        _SpecRow(
          icon: Icons.timelapse_rounded,
          label: context.tr('Thuê tối thiểu', 'Minimum booking'),
          value: context.tr(
            '${item.minBookingHours} giờ',
            '${item.minBookingHours} hours',
          ),
        ),
      if (item.securityDeposit > 0)
        _SpecRow(
          icon: Icons.shield_outlined,
          label: context.tr('Tiền thế chân đảm bảo', 'Security deposit'),
          value: '${_formatPrice(item.securityDeposit)}đ',
        ),
      if (item.cleaningFee > 0)
        _SpecRow(
          icon: Icons.cleaning_services_outlined,
          label: context.tr('Phí vệ sinh', 'Cleaning fee'),
          value: '${_formatPrice(item.cleaningFee)}đ',
        ),
      if (schedule.isNotEmpty)
        _OperatingHoursSpecRow(schedule: schedule)
      else if (item.operatingHours.trim().isNotEmpty)
        _SpecRow(
          icon: Icons.schedule_rounded,
          label: context.tr('Giờ hoạt động', 'Operating hours'),
          value: item.operatingHours.trim(),
        ),
      if (item.artisticStyle.isNotEmpty)
        _SpecRow(
          icon: Icons.palette_outlined,
          label: context.tr('Phong cách', 'Style'),
          value: item.artisticStyle,
        ),
      if (item.backdropTypes.isNotEmpty)
        _SpecRow(
          icon: Icons.wallpaper_rounded,
          label: context.tr('Phông nền', 'Backdrops'),
          value: item.backdropTypes,
        ),
      if (item.powerCapacityAmps != null && item.powerCapacityAmps! > 0)
        _SpecRow(
          icon: Icons.bolt_rounded,
          label: context.tr('Công suất điện', 'Power capacity'),
          value: '${item.powerCapacityAmps}A'
              '${item.hasThreePhasePower ? context.tr(" (Điện 3 pha)", " (3-phase)") : ""}',
        ),
      if (item.supportedProcesses.isNotEmpty)
        _SpecRow(
          icon: Icons.science_outlined,
          label: context.tr('Quy trình tráng rọi', 'Supported processes'),
          value: item.supportedProcesses,
        ),
      if (item.supportedFilmFormats.isNotEmpty)
        _SpecRow(
          icon: Icons.camera_roll_outlined,
          label: context.tr('Khổ film hỗ trợ', 'Supported film formats'),
          value: item.supportedFilmFormats,
        ),
      if (item.enlargerStationCount > 0)
        _SpecRow(
          icon: Icons.highlight_rounded,
          label: context.tr('Trạm máy rọi Enlarger', 'Enlarger stations'),
          value: context.tr(
            '${item.enlargerStationCount} máy rọi',
            '${item.enlargerStationCount} stations',
          ),
        ),
      if (item.safelightTypes.isNotEmpty)
        _SpecRow(
          icon: Icons.flare_rounded,
          label: context.tr('Đèn an toàn Safelight', 'Safelight'),
          value: item.safelightTypes,
        ),
      if (item.waterSupplyDetails.isNotEmpty)
        _SpecRow(
          icon: Icons.water_drop_outlined,
          label: context.tr('Nguồn nước tráng rửa', 'Water supply'),
          value: item.waterSupplyDetails,
        ),
      if (item.chemicalPolicy.isNotEmpty)
        _SpecRow(
          icon: Icons.policy_outlined,
          label: context.tr('Chính sách hóa chất', 'Chemical policy'),
          value: item.chemicalPolicy,
        ),
      if (item.safetyEquipment.isNotEmpty)
        _SpecRow(
          icon: Icons.health_and_safety_outlined,
          label: context.tr('Thiết bị an toàn', 'Safety equipment'),
          value: item.safetyEquipment,
        ),
      if (item.lightingConditions.isNotEmpty)
        _SpecRow(
          icon: Icons.lightbulb_outline_rounded,
          label: context.tr('Ánh sáng', 'Lighting'),
          value: item.lightingConditions,
        ),
      if (item.ventilationDetails.isNotEmpty)
        _SpecRow(
          icon: Icons.air_rounded,
          label: context.tr('Thông gió', 'Ventilation'),
          value: item.ventilationDetails,
        ),
      if (item.acousticDetails.isNotEmpty)
        _SpecRow(
          icon: Icons.graphic_eq_rounded,
          label: context.tr('Cách âm', 'Acoustics'),
          value: item.acousticDetails,
        ),
    ];

    final bool hasSpecs =
        specRows.isNotEmpty || item.lengthM > 0 || hasOperatingHours;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              item.name,
              style: TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.w800,
                color: context.textColor,
                height: 1.25,
              ),
            ),
            const SizedBox(height: 10),
            InkWell(
              onTap: item.location.trim().isNotEmpty ? _handleLocationTap : null,
              borderRadius: BorderRadius.circular(10),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 2),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Padding(
                      padding: EdgeInsets.only(top: 1),
                      child: Icon(
                        Icons.location_on_rounded,
                        color: AppColors.primary,
                        size: 18,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        item.location,
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w500,
                          color: context.textSecColor,
                          height: 1.4,
                          decoration: TextDecoration.underline,
                          decorationColor:
                              context.textSecColor.withValues(alpha: 0.45),
                        ),
                      ),
                    ),
                    const SizedBox(width: 4),
                    Padding(
                      padding: const EdgeInsets.only(top: 2),
                      child: Icon(
                        Icons.open_in_new_rounded,
                        size: 15,
                        color: AppColors.primary.withValues(alpha: 0.85),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            if (item.providerName.isNotEmpty) ...[
              const SizedBox(height: 10),
              Row(
                children: [
                  const Icon(
                    Icons.storefront_rounded,
                    size: 18,
                    color: AppColors.primary,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      item.providerName,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: context.textColor,
                        height: 1.35,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
            ],
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              decoration: BoxDecoration(
                color: AppColors.primary.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.baseline,
                textBaseline: TextBaseline.alphabetic,
                children: [
                  Text(
                    '${_formatPrice(item.pricePerHour)}đ',
                    style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w900,
                      color: AppColors.primary,
                    ),
                  ),
                  const SizedBox(width: 4),
                  Text(
                    context.tr('/ giờ', '/ hour'),
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.bold,
                      color: AppColors.primaryDark,
                    ),
                  ),
                ],
              ),
            ),
          ],
        )
            .animate()
            .fadeIn(duration: 400.ms)
            .slideY(begin: 0.2, curve: Curves.easeOutQuad),
        const SizedBox(height: 18),
        Row(
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: Colors.amber.withValues(alpha: 0.2),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                children: [
                  const Icon(Icons.star_rounded, color: Colors.amber, size: 18),
                  const SizedBox(width: 4),
                  Text(
                    item.ratingLabel,
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      color: context.textColor,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 14),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.people_alt_outlined,
                  size: 17,
                  color: AppColors.textSecondary,
                ),
                const SizedBox(width: 6),
                Text(
                  context.tr(
                    'Tối đa ${item.capacity} người',
                    'Max ${item.capacity} people',
                  ),
                  style: TextStyle(
                    fontWeight: FontWeight.w600,
                    color: context.textSecColor,
                  ),
                ),
              ],
            ),
          ],
        ).animate().fadeIn(delay: 100.ms).slideX(begin: 0.1),
        const SizedBox(height: 28),
        if (hasSpecs && specRows.isNotEmpty) ...[
          Text(
            context.tr(
              'Thông số & Đặc điểm không gian',
              'Space Specs & Features',
            ),
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: context.textColor,
            ),
          ).animate().fadeIn(delay: 150.ms),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: context.cardColor,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: context.borderColor),
            ),
            child: Column(
              children: [
                for (int i = 0; i < specRows.length; i++) ...[
                  specRows[i],
                  if (i < specRows.length - 1) const Divider(height: 22),
                ],
              ],
            ),
          ).animate().fadeIn(delay: 180.ms).slideY(begin: 0.1),
          const SizedBox(height: 28),
        ],
        if (item.location.trim().isNotEmpty) ...[
          SpaceDetailLocationMapSection(
            address: item.location,
            placeName: item.name,
            onOpenMapsTap: _handleLocationTap,
          ),
          const SizedBox(height: 28),
        ],
        Text(
          context.tr('Tiện ích cung cấp', 'Amenities'),
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.bold,
            color: context.textColor,
          ),
        ).animate().fadeIn(delay: 200.ms),
        const SizedBox(height: 14),
        Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [
            ...extraFeatureChips,
            ...item.amenities.where((a) => !extraFeatureChips.contains(a)),
          ].map((amenity) {
            return Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: context.cardColor,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: context.borderColor),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.02),
                    blurRadius: 4,
                    offset: const Offset(0, 2),
                  )
                ],
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.check_circle_rounded,
                    size: 16,
                    color: AppColors.primary,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    amenity,
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      fontSize: 13,
                      color: context.textColor,
                    ),
                  ),
                ],
              ),
            );
          }).toList(),
        ).animate().fadeIn(delay: 300.ms).slideY(begin: 0.1),
      ],
    );
  }
}

class _OperatingHoursSpecRow extends StatelessWidget {
  final Map<String, String> schedule;

  const _OperatingHoursSpecRow({required this.schedule});

  static String _todayKey() {
    switch (DateTime.now().weekday) {
      case DateTime.monday:
        return 'monday';
      case DateTime.tuesday:
        return 'tuesday';
      case DateTime.wednesday:
        return 'wednesday';
      case DateTime.thursday:
        return 'thursday';
      case DateTime.friday:
        return 'friday';
      case DateTime.saturday:
        return 'saturday';
      case DateTime.sunday:
        return 'sunday';
      default:
        return '';
    }
  }

  @override
  Widget build(BuildContext context) {
    final todayKey = _todayKey();
    final entries = schedule.entries.toList();

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: AppColors.primary.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(10),
          ),
          child: const Icon(
            Icons.schedule_rounded,
            color: AppColors.primary,
            size: 18,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                context.tr('Giờ hoạt động', 'Operating hours'),
                style: TextStyle(
                  fontSize: 12,
                  color: context.textSecColor,
                  fontWeight: FontWeight.w500,
                ),
              ),
              const SizedBox(height: 8),
              Column(
                children: entries.map((entry) {
                  final isToday = entry.key == todayKey;
                  final isClosed = entry.value.trim().isEmpty;
                  final dayLabel = ResourceDetailDTO.fullWeekdayLabel(entry.key);
                  final timeText = isClosed
                      ? context.tr('Đóng cửa', 'Closed')
                      : entry.value;

                  return Container(
                    margin: const EdgeInsets.only(bottom: 4),
                    padding: EdgeInsets.symmetric(
                      horizontal: isToday ? 8 : 2,
                      vertical: isToday ? 5 : 3,
                    ),
                    decoration: isToday
                        ? BoxDecoration(
                            color: AppColors.primary.withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(8),
                          )
                        : null,
                    child: Row(
                      children: [
                        Expanded(
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                dayLabel,
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: isToday
                                      ? FontWeight.w700
                                      : FontWeight.w500,
                                  color: isToday
                                      ? AppColors.primary
                                      : context.textSecColor,
                                ),
                              ),
                              if (isToday) ...[
                                const SizedBox(width: 6),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 6,
                                    vertical: 1,
                                  ),
                                  decoration: BoxDecoration(
                                    color: AppColors.primary,
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  child: Text(
                                    context.tr('Hôm nay', 'Today'),
                                    style: const TextStyle(
                                      fontSize: 10,
                                      fontWeight: FontWeight.w700,
                                      color: Colors.white,
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                        Text(
                          timeText,
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight:
                                isToday ? FontWeight.w800 : FontWeight.w700,
                            color: isClosed
                                ? context.textSecColor.withValues(alpha: 0.7)
                                : (isToday
                                    ? AppColors.primary
                                    : context.textColor),
                          ),
                        ),
                      ],
                    ),
                  );
                }).toList(),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _SpecRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;

  const _SpecRow({
    required this.icon,
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: AppColors.primary.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(icon, color: AppColors.primary, size: 18),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: TextStyle(
                  fontSize: 12,
                  color: context.textSecColor,
                  fontWeight: FontWeight.w500,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                value,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.bold,
                  color: context.textColor,
                  height: 1.35,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
