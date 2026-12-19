import 'package:flutter/material.dart';
import 'package:film_photography_platform/core/localization/app_locale.dart';
import '../../../core/theme/app_colors.dart';
import '../models/booking_item.dart';

class StudioComparisonTable extends StatelessWidget {
  final int selectedSpaceTab;
  final String spaceLabel;
  final BookingItem item1;
  final BookingItem item2;

  const StudioComparisonTable({
    super.key,
    required this.selectedSpaceTab,
    required this.spaceLabel,
    required this.item1,
    required this.item2,
  });

  String _formatDimensions(BuildContext context, BookingItem item) {
    if (item.lengthM > 0 && item.widthM > 0) {
      final area = (item.lengthM * item.widthM).toStringAsFixed(0);
      final heightPart = item.heightM > 0 ? ' × ${item.heightM}m' : '';
      return '${item.lengthM}m × ${item.widthM}m$heightPart (~${area}m²)';
    }
    return context.tr('Đang cập nhật', 'Updating');
  }

  String _formatPrice(BuildContext context, double price) {
    final formatted = price.toInt().toString().replaceAllMapped(
          RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'),
          (m) => '${m[1]}.',
        );
    return context.tr('$formattedđ / giờ', '$formattedđ / hr');
  }

  @override
  Widget build(BuildContext context) {
    context.isEnglish;
    return Container(
      decoration: BoxDecoration(
        color: context.cardColor,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: context.borderColor),
        boxShadow: [
          BoxShadow(
            color:
                Colors.black.withValues(alpha: context.isDark ? 0.2 : 0.05),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        children: [
          _CompHeader(spaceLabel: spaceLabel),
          _CompRow(
            label: context.tr('Đơn giá thuê', 'Hourly rate'),
            val1: _formatPrice(context, item1.pricePerHour),
            val2: _formatPrice(context, item2.pricePerHour),
          ),
          if (item1.dailyRate > 0 || item2.dailyRate > 0)
            _CompRow(
              label: context.tr('Giá ngày (8h)', 'Daily rate (8h)'),
              val1: item1.dailyRate > 0
                  ? '${item1.dailyRate.toInt().toString().replaceAllMapped(RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'), (m) => '${m[1]}.')}đ'
                  : '—',
              val2: item2.dailyRate > 0
                  ? '${item2.dailyRate.toInt().toString().replaceAllMapped(RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'), (m) => '${m[1]}.')}đ'
                  : '—',
            ),
          _CompRow(
            label: context.tr('Đánh giá ⭐', 'Rating ⭐'),
            val1: item1.ratingLabel,
            val2: item2.ratingLabel,
          ),
          _CompRow(
            label: context.tr('Vị trí', 'Location'),
            val1: item1.location,
            val2: item2.location,
          ),
          _CompRow(
            label: context.tr('Sức chứa', 'Capacity'),
            val1: context.tr(
              'Tối đa ${item1.capacity} người',
              'Up to ${item1.capacity} people',
            ),
            val2: context.tr(
              'Tối đa ${item2.capacity} người',
              'Up to ${item2.capacity} people',
            ),
          ),
          _CompRow(
            label: context.tr('Thuê tối thiểu', 'Min hours'),
            val1: context.tr(
              '${item1.minBookingHours} giờ',
              '${item1.minBookingHours} hr(s)',
            ),
            val2: context.tr(
              '${item2.minBookingHours} giờ',
              '${item2.minBookingHours} hr(s)',
            ),
          ),
          if (selectedSpaceTab == 0) ...[
            _CompRow(
              label: context.tr('Kích thước', 'Dimensions'),
              val1: _formatDimensions(context, item1),
              val2: _formatDimensions(context, item2),
            ),
            _CompRow(
              label: context.tr('Phong cách', 'Style'),
              val1: item1.artisticStyle.isNotEmpty
                  ? item1.artisticStyle
                  : context.tr('Tiêu chuẩn Film', 'Film Standard'),
              val2: item2.artisticStyle.isNotEmpty
                  ? item2.artisticStyle
                  : context.tr('Tiêu chuẩn Film', 'Film Standard'),
            ),
            _CompRow(
              label: context.tr('Ánh sáng', 'Lighting'),
              val1: item1.lightingConditions.isNotEmpty
                  ? item1.lightingConditions
                  : (item1.hasNaturalLight
                      ? context.tr('Có ánh sáng tự nhiên', 'Natural light')
                      : context.tr('Đang cập nhật', 'Updating')),
              val2: item2.lightingConditions.isNotEmpty
                  ? item2.lightingConditions
                  : (item2.hasNaturalLight
                      ? context.tr('Có ánh sáng tự nhiên', 'Natural light')
                      : context.tr('Đang cập nhật', 'Updating')),
            ),
            if (item1.backdropTypes.isNotEmpty ||
                item2.backdropTypes.isNotEmpty)
              _CompRow(
                label: context.tr('Phông nền', 'Backdrops'),
                val1: item1.backdropTypes.isNotEmpty
                    ? item1.backdropTypes
                    : '—',
                val2: item2.backdropTypes.isNotEmpty
                    ? item2.backdropTypes
                    : '—',
              ),
          ] else ...[
            _CompRow(
              label: context.tr('Quy trình tráng', 'Processes'),
              val1: item1.supportedProcesses.isNotEmpty
                  ? item1.supportedProcesses
                  : 'B&W / C-41',
              val2: item2.supportedProcesses.isNotEmpty
                  ? item2.supportedProcesses
                  : 'B&W / C-41',
            ),
            if (item1.supportedFilmFormats.isNotEmpty ||
                item2.supportedFilmFormats.isNotEmpty)
              _CompRow(
                label: context.tr('Khổ film', 'Film formats'),
                val1: item1.supportedFilmFormats.isNotEmpty
                    ? item1.supportedFilmFormats
                    : '35mm / 120',
                val2: item2.supportedFilmFormats.isNotEmpty
                    ? item2.supportedFilmFormats
                    : '35mm / 120',
              ),
            if (item1.enlargerStationCount > 0 ||
                item2.enlargerStationCount > 0)
              _CompRow(
                label: context.tr('Máy rọi', 'Enlargers'),
                val1: context.tr(
                  '${item1.enlargerStationCount} trạm',
                  '${item1.enlargerStationCount} station(s)',
                ),
                val2: context.tr(
                  '${item2.enlargerStationCount} trạm',
                  '${item2.enlargerStationCount} station(s)',
                ),
              ),
            _CompRow(
              label: context.tr('Thông gió', 'Ventilation'),
              val1: item1.ventilationDetails.isNotEmpty
                  ? item1.ventilationDetails
                  : context.tr('Tiêu chuẩn phòng tối', 'Darkroom standard'),
              val2: item2.ventilationDetails.isNotEmpty
                  ? item2.ventilationDetails
                  : context.tr('Tiêu chuẩn phòng tối', 'Darkroom standard'),
            ),
          ],
          _CompRow(
            label: context.tr('Giờ hoạt động', 'Hours'),
            val1: item1.operatingHours.isNotEmpty
                ? item1.operatingHours
                : context.tr('Theo lịch mở', 'By open schedule'),
            val2: item2.operatingHours.isNotEmpty
                ? item2.operatingHours
                : context.tr('Theo lịch mở', 'By open schedule'),
          ),
          _CompRow(
            label: context.tr('Số tiện ích', 'Amenities'),
            val1: context.tr(
              '${item1.amenities.length} trang bị',
              '${item1.amenities.length} items',
            ),
            val2: context.tr(
              '${item2.amenities.length} trang bị',
              '${item2.amenities.length} items',
            ),
          ),
        ],
      ),
    );
  }
}

class _CompHeader extends StatelessWidget {
  final String spaceLabel;

  const _CompHeader({required this.spaceLabel});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: context.inputColor,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
      ),
      child: Row(
        children: [
          SizedBox(
            width: 90,
            child: Text(
              context.tr('Tiêu chí', 'Criteria'),
              style: TextStyle(
                fontWeight: FontWeight.bold,
                color: context.textSecColor,
                fontSize: 12,
              ),
            ),
          ),
          Expanded(
            child: Text(
              '$spaceLabel 1',
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontWeight: FontWeight.bold,
                color: AppColors.primary,
                fontSize: 12,
              ),
            ),
          ),
          Expanded(
            child: Text(
              '$spaceLabel 2',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontWeight: FontWeight.bold,
                color: context.textColor,
                fontSize: 12,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _CompRow extends StatelessWidget {
  final String label;
  final String val1;
  final String val2;

  const _CompRow({
    required this.label,
    required this.val1,
    required this.val2,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        border: Border(
          bottom: BorderSide(color: context.borderColor, width: 0.5),
        ),
      ),
      child: Row(
        children: [
          SizedBox(
            width: 90,
            child: Text(
              label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: context.textSecColor,
              ),
            ),
          ),
          Expanded(
            child: Text(
              val1,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.bold,
                color: context.textColor,
              ),
            ),
          ),
          Expanded(
            child: Text(
              val2,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.bold,
                color: context.textColor,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class StudioComparisonEmptyState extends StatelessWidget {
  final int selectedSpaceTab;
  final String spaceLabel;
  final int availableCount;
  final VoidCallback onReload;

  const StudioComparisonEmptyState({
    super.key,
    required this.selectedSpaceTab,
    required this.spaceLabel,
    required this.availableCount,
    required this.onReload,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              selectedSpaceTab == 0
                  ? Icons.camera_alt_outlined
                  : Icons.wb_twilight_rounded,
              size: 56,
              color: AppColors.textHint,
            ),
            const SizedBox(height: 14),
            Text(
              context.tr(
                'Cần ít nhất 2 $spaceLabel để so sánh cùng loại',
                'At least 2 ${spaceLabel}s are needed to compare',
              ),
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
                color: context.textColor,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              context.tr(
                'Hiện có $availableCount $spaceLabel khả dụng.',
                'Currently $availableCount $spaceLabel available.',
              ),
              style: TextStyle(
                fontSize: 13,
                color: context.textSecColor,
              ),
            ),
            const SizedBox(height: 12),
            TextButton.icon(
              onPressed: onReload,
              style: TextButton.styleFrom(
                foregroundColor: AppColors.primary,
              ),
              icon: const Icon(Icons.refresh_rounded),
              label: Text(context.tr('Tải lại dữ liệu', 'Reload data')),
            ),
          ],
        ),
      ),
    );
  }
}
