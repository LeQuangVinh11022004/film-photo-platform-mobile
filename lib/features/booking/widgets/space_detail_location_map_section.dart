import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:film_photography_platform/core/localization/app_locale.dart';
import '../../../core/theme/app_colors.dart';
import '../services/nominatim_geocoding_service.dart';

class SpaceDetailLocationMapSection extends StatefulWidget {
  final String address;
  final String placeName;
  final VoidCallback? onOpenMapsTap;

  const SpaceDetailLocationMapSection({
    super.key,
    required this.address,
    required this.placeName,
    this.onOpenMapsTap,
  });

  @override
  State<SpaceDetailLocationMapSection> createState() =>
      _SpaceDetailLocationMapSectionState();
}

class _SpaceDetailLocationMapSectionState
    extends State<SpaceDetailLocationMapSection> {
  final MapController _mapController = MapController();
  NominatimLocation? _location;
  bool _isLoading = true;
  bool _hasError = false;
  double _currentZoom = 16.0;

  @override
  void initState() {
    super.initState();
    _resolveCoordinates();
  }

  @override
  void didUpdateWidget(covariant SpaceDetailLocationMapSection oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.address.trim() != widget.address.trim()) {
      _resolveCoordinates();
    }
  }

  Future<void> _resolveCoordinates({bool forceRefresh = false}) async {
    final address = widget.address.trim();
    if (address.isEmpty) {
      setState(() {
        _location = null;
        _isLoading = false;
        _hasError = true;
      });
      return;
    }

    setState(() {
      _isLoading = true;
      _hasError = false;
    });

    final result = await NominatimGeocodingService.geocodeAddress(
      address,
      forceRefresh: forceRefresh,
    );

    if (!mounted) return;
    setState(() {
      _location = result;
      _isLoading = false;
      _hasError = result == null;
    });
  }

  void _recenterMap() {
    final coords = _location?.coordinates;
    if (coords == null) return;
    _currentZoom = 16.0;
    _mapController.move(coords, _currentZoom);
  }

  void _zoomBy(double delta) {
    final coords = _location?.coordinates;
    if (coords == null) return;
    final nextZoom = (_currentZoom + delta).clamp(3.0, 19.0);
    _currentZoom = nextZoom;
    _mapController.move(_mapController.camera.center, nextZoom);
  }

  Future<void> _handleOpenMaps() async {
    if (widget.onOpenMapsTap != null) {
      widget.onOpenMapsTap!();
      return;
    }
    await NominatimGeocodingService.openAddressInMapsApp(widget.address);
  }

  @override
  Widget build(BuildContext context) {
    final address = widget.address.trim();
    if (address.isEmpty) return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              context.tr('Vị trí trên bản đồ', 'Location on map'),
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: context.textColor,
              ),
            ),
            InkWell(
              onTap: _handleOpenMaps,
              borderRadius: BorderRadius.circular(10),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.directions_rounded,
                      size: 16,
                      color: AppColors.primary,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      context.tr('Mở bản đồ', 'Open Maps'),
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: AppColors.primary,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ).animate().fadeIn(delay: 190.ms),
        const SizedBox(height: 12),
        Container(
          decoration: BoxDecoration(
            color: context.cardColor,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: context.borderColor),
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                height: 220,
                width: double.infinity,
                child: _buildMapBody(context),
              ),
              InkWell(
                onTap: _handleOpenMaps,
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(7),
                        decoration: BoxDecoration(
                          color: AppColors.primary.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(9),
                        ),
                        child: const Icon(
                          Icons.location_on_rounded,
                          size: 16,
                          color: AppColors.primary,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          address,
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: context.textColor,
                            height: 1.35,
                          ),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Icon(
                        Icons.open_in_new_rounded,
                        size: 16,
                        color: context.textSecColor,
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ).animate().fadeIn(delay: 210.ms).slideY(begin: 0.08),
      ],
    );
  }

  Widget _buildMapBody(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    if (_isLoading) {
      return Container(
        color: isDark
            ? Colors.white.withValues(alpha: 0.04)
            : Colors.black.withValues(alpha: 0.03),
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox(
                width: 24,
                height: 24,
                child: CircularProgressIndicator(
                  strokeWidth: 2.5,
                  color: AppColors.primary,
                ),
              ),
              const SizedBox(height: 10),
              Text(
                context.tr('Đang tải bản đồ...', 'Loading map...'),
                style: TextStyle(
                  fontSize: 13,
                  color: context.textSecColor,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      );
    }

    if (_hasError || _location == null) {
      return Container(
        color: isDark
            ? Colors.white.withValues(alpha: 0.04)
            : Colors.black.withValues(alpha: 0.03),
        padding: const EdgeInsets.all(20),
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.map_outlined,
                size: 36,
                color: context.textSecColor,
              ),
              const SizedBox(height: 8),
              Text(
                context.tr(
                  'Không thể định vị địa chỉ trên bản đồ',
                  'Could not locate address on map',
                ),
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: context.textSecColor,
                ),
              ),
              const SizedBox(height: 10),
              TextButton.icon(
                onPressed: () => _resolveCoordinates(forceRefresh: true),
                icon: const Icon(Icons.refresh_rounded, size: 16),
                label: Text(context.tr('Thử lại', 'Retry')),
                style: TextButton.styleFrom(
                  foregroundColor: AppColors.primary,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 6,
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }

    final LatLng pinCoords = _location!.coordinates;

    return Stack(
      children: [
        FlutterMap(
          mapController: _mapController,
          options: MapOptions(
            initialCenter: pinCoords,
            initialZoom: _currentZoom,
            minZoom: 3,
            maxZoom: 19,
            interactionOptions: const InteractionOptions(
              flags: InteractiveFlag.all & ~InteractiveFlag.rotate,
            ),
            onPositionChanged: (camera, _) {
              _currentZoom = camera.zoom;
            },
          ),
          children: [
            TileLayer(
              urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
              userAgentPackageName:
                  'com.fa26se091.film_photography_platform',
              maxNativeZoom: 19,
            ),
            MarkerLayer(
              markers: [
                Marker(
                  point: pinCoords,
                  width: 52,
                  height: 52,
                  alignment: Alignment.topCenter,
                  child: const _MapLocationPin(),
                ),
              ],
            ),
          ],
        ),
        // Zoom & recenter controls
        Positioned(
          right: 10,
          bottom: 10,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _MapControlButton(
                icon: Icons.my_location_rounded,
                tooltip: context.tr('Về vị trí ghim', 'Center on pin'),
                onTap: _recenterMap,
              ),
              const SizedBox(height: 6),
              _MapControlButton(
                icon: Icons.add_rounded,
                tooltip: context.tr('Phóng to', 'Zoom in'),
                onTap: () => _zoomBy(1),
              ),
              const SizedBox(height: 4),
              _MapControlButton(
                icon: Icons.remove_rounded,
                tooltip: context.tr('Thu nhỏ', 'Zoom out'),
                onTap: () => _zoomBy(-1),
              ),
            ],
          ),
        ),
        // OpenStreetMap attribution badge
        Positioned(
          left: 8,
          bottom: 8,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
            decoration: BoxDecoration(
              color: Colors.black.withValues(alpha: 0.55),
              borderRadius: BorderRadius.circular(6),
            ),
            child: const Text(
              '© OpenStreetMap',
              style: TextStyle(
                color: Colors.white,
                fontSize: 10,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _MapLocationPin extends StatelessWidget {
  const _MapLocationPin();

  @override
  Widget build(BuildContext context) {
    return Stack(
      alignment: Alignment.center,
      children: [
        // Subtle pulse ring behind the pin
        Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: AppColors.primary.withValues(alpha: 0.22),
          ),
        ),
        // Crisp pin icon with white backing for strong contrast on map tiles
        const Icon(
          Icons.location_on_rounded,
          color: Colors.white,
          size: 40,
        ),
        const Icon(
          Icons.location_on_rounded,
          color: AppColors.primary,
          size: 34,
        ),
      ],
    );
  }
}

class _MapControlButton extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;

  const _MapControlButton({
    required this.icon,
    required this.tooltip,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: context.cardColor.withValues(alpha: 0.94),
        elevation: 2,
        shadowColor: Colors.black26,
        borderRadius: BorderRadius.circular(8),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(8),
          child: SizedBox(
            width: 32,
            height: 32,
            child: Icon(
              icon,
              size: 18,
              color: context.textColor,
            ),
          ),
        ),
      ),
    );
  }
}
