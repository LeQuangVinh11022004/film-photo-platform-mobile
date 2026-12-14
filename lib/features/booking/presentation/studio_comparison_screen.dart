import 'package:flutter/material.dart';
import 'package:film_photography_platform/core/localization/app_locale.dart';
import '../../../core/theme/app_colors.dart';
import '../models/booking_api_models.dart';
import '../models/booking_item.dart';
import '../services/booking_api_service.dart';
import '../widgets/studio_comparison_picker_row.dart';
import '../widgets/studio_comparison_tab_bar.dart';
import '../widgets/studio_comparison_table.dart';

class StudioComparisonScreen extends StatefulWidget {
  const StudioComparisonScreen({super.key});

  @override
  State<StudioComparisonScreen> createState() => _StudioComparisonScreenState();
}

class _StudioComparisonScreenState extends State<StudioComparisonScreen> {
  final BookingApiService _bookingApiService = BookingApiService();

  /// 0 = So sánh 2 Studio, 1 = So sánh 2 Phòng Tối (Darkroom)
  int _selectedSpaceTab = 0;

  List<BookingItem> _studios = [];
  List<BookingItem> _darkrooms = [];

  BookingItem? _studio1;
  BookingItem? _studio2;
  BookingItem? _darkroom1;
  BookingItem? _darkroom2;

  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadLiveSpaces();
  }

  Future<void> _loadLiveSpaces() async {
    setState(() => _isLoading = true);
    try {
      final searchResults = await Future.wait([
        _bookingApiService.searchSpaces(
          spaceType: 'STUDIO',
          page: 1,
          pageSize: 50,
        ),
        _bookingApiService.searchSpaces(
          spaceType: 'DARKROOM',
          page: 1,
          pageSize: 50,
        ),
      ]);

      List<BookingItem> studios;
      List<BookingItem> darkrooms;

      if (searchResults[0] != null || searchResults[1] != null) {
        studios =
            searchResults[0]?.items.map((e) => e.toBookingItem()).toList() ??
                [];
        darkrooms =
            searchResults[1]?.items.map((e) => e.toBookingItem()).toList() ??
                [];
      } else {
        final results = await Future.wait<List<ResourceItemResponseDTO>>([
          _bookingApiService.getStudios(),
          _bookingApiService.getDarkrooms(),
        ]);
        if (!mounted) return;
        final rawStudios = results[0].map((e) => e.toBookingItem()).toList();
        final rawDarkrooms = results[1].map((e) => e.toBookingItem()).toList();
        final enriched = await Future.wait([
          _bookingApiService.enrichSpaceRatings(rawStudios),
          _bookingApiService.enrichSpaceRatings(rawDarkrooms),
        ]);
        studios = enriched[0];
        darkrooms = enriched[1];
      }
      if (!mounted) return;

      setState(() {
        _studios = studios;
        _darkrooms = darkrooms;
        _studio1 = studios.isNotEmpty ? studios[0] : null;
        _studio2 = studios.length > 1 ? studios[1] : _studio1;
        _darkroom1 = darkrooms.isNotEmpty ? darkrooms[0] : null;
        _darkroom2 = darkrooms.length > 1 ? darkrooms[1] : _darkroom1;

        // Nếu Studio < 2 nhưng Darkroom >= 2 thì tự chuyển sang tab Phòng Tối
        if (studios.length < 2 && darkrooms.length >= 2) {
          _selectedSpaceTab = 1;
        }
        _isLoading = false;
      });
      await _syncCurrentPairFromCompareApi();
    } catch (_) {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  Future<void> _syncCurrentPairFromCompareApi() async {
    final isStudioTab = _selectedSpaceTab == 0;
    final first = isStudioTab ? _studio1 : _darkroom1;
    final second = isStudioTab ? _studio2 : _darkroom2;
    if (first == null ||
        second == null ||
        first.id.trim().toLowerCase() == second.id.trim().toLowerCase()) {
      return;
    }
    final compared = await _bookingApiService.compareSpaces(
      spaceType: isStudioTab ? 'STUDIO' : 'DARKROOM',
      ids: [first.id, second.id],
    );
    if (!mounted || compared == null || compared.spaces.length < 2) return;

    final byId = <String, BookingItem>{
      for (final s in compared.spaces)
        s.spaceId.trim().toLowerCase(): s.toBookingItem(),
    };
    final updated1 = byId[first.id.trim().toLowerCase()];
    final updated2 = byId[second.id.trim().toLowerCase()];
    if (updated1 == null && updated2 == null) return;

    setState(() {
      if (isStudioTab) {
        if (updated1 != null) _studio1 = updated1;
        if (updated2 != null) _studio2 = updated2;
      } else {
        if (updated1 != null) _darkroom1 = updated1;
        if (updated2 != null) _darkroom2 = updated2;
      }
    });
  }

  List<BookingItem> get _currentList =>
      _selectedSpaceTab == 0 ? _studios : _darkrooms;

  BookingItem? get _currentItem1 =>
      _selectedSpaceTab == 0 ? _studio1 : _darkroom1;

  BookingItem? get _currentItem2 =>
      _selectedSpaceTab == 0 ? _studio2 : _darkroom2;

  String _spaceLabel(BuildContext context) => _selectedSpaceTab == 0
      ? context.tr('Studio', 'Studio')
      : context.tr('Phòng Tối', 'Darkroom');

  @override
  Widget build(BuildContext context) {
    context.isEnglish;
    return Scaffold(
      backgroundColor: context.bgColor,
      appBar: AppBar(
        backgroundColor: context.bgColor,
        surfaceTintColor: Colors.transparent,
        title: Text(context.tr('So Sánh Không Gian', 'Compare Spaces')),
      ),
      body: SafeArea(
        child: _isLoading
            ? const Center(
                child: CircularProgressIndicator(color: AppColors.primary),
              )
            : Column(
                children: [
                  StudioComparisonTabBar(
                    selectedTab: _selectedSpaceTab,
                    studioCount: _studios.length,
                    darkroomCount: _darkrooms.length,
                    onTabChanged: (tab) {
                      setState(() => _selectedSpaceTab = tab);
                      _syncCurrentPairFromCompareApi();
                    },
                  ),
                  Expanded(
                    child: _buildComparisonBody(),
                  ),
                ],
              ),
      ),
    );
  }

  Widget _buildComparisonBody() {
    final list = _currentList;
    final item1 = _currentItem1;
    final item2 = _currentItem2;
    final spaceLabel = _spaceLabel(context);

    if (list.length < 2 || item1 == null || item2 == null) {
      return StudioComparisonEmptyState(
        selectedSpaceTab: _selectedSpaceTab,
        spaceLabel: spaceLabel,
        availableCount: list.length,
        onReload: _loadLiveSpaces,
      );
    }

    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      physics: const BouncingScrollPhysics(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            context.tr(
              'So Sánh Trực Quan 2 $spaceLabel',
              'Side-by-Side Comparison of 2 ${spaceLabel}s',
            ),
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: context.textColor,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            _selectedSpaceTab == 0
                ? context.tr(
                    'Đối chiếu mức giá, diện tích, ánh sáng & phong cách giữa 2 Studio',
                    'Compare pricing, dimensions, lighting & style between 2 Studios',
                  )
                : context.tr(
                    'Đối chiếu mức giá, quy trình tráng rọi, thông gió & tiện ích giữa 2 Phòng Tối',
                    'Compare pricing, processing workflows, ventilation & amenities between 2 Darkrooms',
                  ),
            style: TextStyle(
              fontSize: 13,
              color: context.textSecColor,
            ),
          ),
          const SizedBox(height: 20),
          StudioComparisonPickerRow(
            item1: item1,
            item2: item2,
            options: list,
            onItem1Changed: (val) {
              setState(() {
                if (_selectedSpaceTab == 0) {
                  _studio1 = val;
                } else {
                  _darkroom1 = val;
                }
              });
              _syncCurrentPairFromCompareApi();
            },
            onItem2Changed: (val) {
              setState(() {
                if (_selectedSpaceTab == 0) {
                  _studio2 = val;
                } else {
                  _darkroom2 = val;
                }
              });
              _syncCurrentPairFromCompareApi();
            },
          ),
          const SizedBox(height: 24),
          StudioComparisonTable(
            selectedSpaceTab: _selectedSpaceTab,
            spaceLabel: spaceLabel,
            item1: item1,
            item2: item2,
          ),
          const SizedBox(height: 28),
          Row(
            children: [
              Expanded(
                child: ElevatedButton(
                  onPressed: () {
                    Navigator.pushNamed(context, '/detail', arguments: item1);
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: Text(
                    context.tr('Đặt $spaceLabel 1', 'Book $spaceLabel 1'),
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      fontSize: 13,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: OutlinedButton(
                  onPressed: () {
                    Navigator.pushNamed(context, '/detail', arguments: item2);
                  },
                  style: OutlinedButton.styleFrom(
                    foregroundColor: context.isDark
                        ? AppColors.primaryLight
                        : AppColors.primary,
                    side: BorderSide(
                      color: context.isDark
                          ? AppColors.primaryLight
                          : AppColors.primary,
                      width: 1.5,
                    ),
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: Text(
                    context.tr('Đặt $spaceLabel 2', 'Book $spaceLabel 2'),
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 13,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
