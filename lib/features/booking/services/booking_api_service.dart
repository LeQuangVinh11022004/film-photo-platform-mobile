import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:film_photography_platform/core/localization/app_locale.dart';
import '../../../core/network/api_client.dart';
import '../../../core/services/app_data_sync_service.dart';
import '../../../core/utils/timezone_utils.dart';
import '../models/booking_api_models.dart';
import '../models/booking_item.dart';
import 'review_api_service.dart';

class BookingApiService {
  // Singleton pattern
  static final BookingApiService _instance = BookingApiService._internal();
  factory BookingApiService() => _instance;
  BookingApiService._internal();

  final ApiClient _apiClient = ApiClient();
  final Map<String, ({double rating, int reviewCount})> _spaceRatingCache = {};

  /// Cập nhật cache điểm đánh giá & số lượt đánh giá của 1 Studio/Darkroom sau khi tải hoặc gửi review mới.
  void updateCachedSpaceRating(
    String spaceId,
    double averageRating, {
    int? reviewCount,
  }) {
    final key = spaceId.trim().toLowerCase();
    if (key.isEmpty || averageRating <= 0) return;
    final prev = _spaceRatingCache[key];
    _spaceRatingCache[key] = (
      rating: averageRating,
      reviewCount: reviewCount ?? prev?.reviewCount ?? 1,
    );
  }

  /// Đồng bộ điểm đánh giá & số lượt đánh giá thực tế từ Review API cho danh sách Studio & Phòng tối.
  /// Gọi song song với pageSize=1 để rất nhẹ và có cache trong phiên.
  Future<List<BookingItem>> enrichSpaceRatings(
    List<BookingItem> items, {
    bool forceRefresh = false,
  }) async {
    if (items.isEmpty) return items;

    final reviewService = ReviewApiService();
    final targets = items.where((item) {
      if (item.category != BookingCategory.studio &&
          item.category != BookingCategory.darkroom) {
        return false;
      }
      if (item.id.trim().length < 32) return false;
      final key = item.id.trim().toLowerCase();
      return forceRefresh || !_spaceRatingCache.containsKey(key);
    }).toList();

    if (targets.isNotEmpty) {
      await Future.wait(targets.map((item) async {
        try {
          final page = item.category == BookingCategory.darkroom
              ? await reviewService.getDarkroomReviews(
                  darkroomId: item.id,
                  page: 1,
                  pageSize: 1,
                )
              : await reviewService.getStudioReviews(
                  studioId: item.id,
                  page: 1,
                  pageSize: 1,
                );
          if (page != null) {
            _spaceRatingCache[item.id.trim().toLowerCase()] = (
              rating: page.totalReviews > 0 ? page.averageRating : 0.0,
              reviewCount: page.totalReviews,
            );
          }
        } catch (_) {
          // Giữ nguyên rating hiện có nếu không tải được
        }
      }));
    }

    return items.map((item) {
      final cached = _spaceRatingCache[item.id.trim().toLowerCase()];
      if (cached != null) {
        return item.copyWith(
          rating: cached.rating > 0 ? cached.rating : item.rating,
          reviewCount: cached.reviewCount > 0 ? cached.reviewCount : item.reviewCount,
        );
      }
      return item;
    }).toList();
  }

  /// Lấy danh sách Studios (/api/photographer/studios)
  Future<List<ResourceItemResponseDTO>> getStudios({
    String? fromDate,
    String? toDate,
  }) async {
    try {
      String queryParams = '';
      final utcRange = TimezoneUtils.expandLocalDateRangeToUtcQuery(
        fromDate,
        toDate,
      );
      if (utcRange.fromDate != null && utcRange.toDate != null) {
        queryParams =
            '?fromDate=${utcRange.fromDate}&toDate=${utcRange.toDate}';
      }

      final response = await _apiClient.get('/api/photographer/studios$queryParams');
      if (kDebugMode) {
        print('getStudios status: ${response.statusCode}');
        print('getStudios body: ${response.body}');
      }

      if (response.statusCode == 200) {
        final decoded = jsonDecode(response.body);
        final jsonList = _extractJsonList(decoded);
        return jsonList
            .map((e) =>
            ResourceItemResponseDTO.fromJson(e as Map<String, dynamic>))
            .toList();
      } else {
        if (kDebugMode) print('Failed to get studios (${response.statusCode}): ${response.body}');
        return [];
      }
    } catch (e, stack) {
      if (kDebugMode) print('getStudios API Error: $e\n$stack');
      return [];
    }
  }

  /// Lấy danh sách Darkrooms (/api/photographer/darkrooms)
  Future<List<ResourceItemResponseDTO>> getDarkrooms({
    String? fromDate,
    String? toDate,
  }) async {
    try {
      String queryParams = '';
      final utcRange = TimezoneUtils.expandLocalDateRangeToUtcQuery(
        fromDate,
        toDate,
      );
      if (utcRange.fromDate != null && utcRange.toDate != null) {
        queryParams =
            '?fromDate=${utcRange.fromDate}&toDate=${utcRange.toDate}';
      }

      final response = await _apiClient.get('/api/photographer/darkrooms$queryParams');
      if (kDebugMode) {
        print('getDarkrooms status: ${response.statusCode}');
        print('getDarkrooms body: ${response.body}');
      }

      if (response.statusCode == 200) {
        final decoded = jsonDecode(response.body);
        final jsonList = _extractJsonList(decoded);
        return jsonList
            .map((e) =>
            ResourceItemResponseDTO.fromJson(e as Map<String, dynamic>))
            .toList();
      } else {
        if (kDebugMode) print('Failed to get darkrooms (${response.statusCode}): ${response.body}');
        return [];
      }
    } catch (e, stack) {
      if (kDebugMode) print('getDarkrooms API Error: $e\n$stack');
      return [];
    }
  }

  /// Lấy danh sách khung giờ trống của một Space (Studio/Darkroom)
  /// `fromDate` và `toDate` có định dạng 'YYYY-MM-DD'
  Future<List<ProviderSpaceAvailabilityResponseDTO>> getAvailableSlots({
    required String spaceId,
    String? fromDate,
    String? toDate,
    bool throwOnError = false,
  }) async {
    try {
      String queryParams = '';
      final utcRange = TimezoneUtils.expandLocalDateRangeToUtcQuery(
        fromDate,
        toDate,
      );
      if (utcRange.fromDate != null && utcRange.toDate != null) {
        queryParams =
            '?fromDate=${utcRange.fromDate}&toDate=${utcRange.toDate}';
      }

      final response = await _apiClient.get('/api/photographer/spaces/$spaceId/availability$queryParams');

      if (response.statusCode == 200) {
        final decoded = jsonDecode(response.body);
        final jsonList = _extractJsonList(decoded);
        return jsonList
            .map((e) => ProviderSpaceAvailabilityResponseDTO.fromJson(
            e as Map<String, dynamic>))
            .toList();
      } else {
        if (kDebugMode) print('Failed to get slots: ${response.body}');
        if (throwOnError) {
          throw StateError(
            appTr(
              'Không thể tải lịch phòng (HTTP ${response.statusCode}).',
              'Unable to load space availability (HTTP ${response.statusCode}).',
            ),
          );
        }
        return [];
      }
    } catch (e) {
      if (kDebugMode) print('getAvailableSlots API Error: $e');
      if (throwOnError) rethrow;
      return [];
    }
  }

  /// Lấy danh sách khung giờ trống để đặt theo giờ linh hoạt
  /// (`GET /api/photographer/spaces/{spaceId}/availability/hourly?date=YYYY-MM-DD`, `date` tính theo UTC).
  Future<List<HourlyAvailabilityWindowDTO>> getHourlyAvailability({
    required String spaceId,
    required String date,
  }) async {
    final trimmedSpace = spaceId.trim();
    final trimmedDate = date.trim();
    if (trimmedSpace.isEmpty || trimmedDate.isEmpty) return [];
    try {
      final response = await _apiClient.get(
        '/api/photographer/spaces/$trimmedSpace/availability/hourly?date=${Uri.encodeQueryComponent(trimmedDate)}',
      );
      if (response.statusCode == 200 && response.body.trim().isNotEmpty) {
        final decoded = jsonDecode(response.body);
        final jsonList = _extractJsonList(decoded);
        return jsonList
            .whereType<Map<String, dynamic>>()
            .map(HourlyAvailabilityWindowDTO.fromJson)
            .toList();
      }
      if (kDebugMode) {
        print(
          'getHourlyAvailability failed (${response.statusCode}): ${response.body}',
        );
      }
      return [];
    } catch (e) {
      if (kDebugMode) print('getHourlyAvailability API Error: $e');
      return [];
    }
  }

  /// Lấy các dải giờ trống theo ngày lịch giờ Việt Nam (`UTC+7`).
  /// Do một ngày lịch Việt Nam (00:00..23:59 ICT) giao với 2 ngày UTC (`D-1` cho 00:00..06:59 ICT và `D` cho 07:00..23:59 ICT),
  /// hàm truy vấn song song cả 2 ngày UTC và lọc các khoảng giờ có thời điểm bắt đầu theo giờ Việt Nam thuộc `localDate`.
  Future<List<HourlyAvailabilityWindowDTO>> getHourlyAvailabilityForLocalDate({
    required String spaceId,
    required DateTime localDate,
  }) async {
    String fmtDate(DateTime d) =>
        '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

    final prevDay =
        DateTime(localDate.year, localDate.month, localDate.day).subtract(
      const Duration(days: 1),
    );
    final results = await Future.wait([
      getHourlyAvailability(spaceId: spaceId, date: fmtDate(prevDay)),
      getHourlyAvailability(spaceId: spaceId, date: fmtDate(localDate)),
    ]);

    final localDayStart = TimezoneUtils.vietnamDateTime(
      localDate.year,
      localDate.month,
      localDate.day,
    );
    final localDayEnd = localDayStart.add(const Duration(days: 1));
    final utcDayStart = localDayStart.toUtc();
    final utcDayEnd = localDayEnd.toUtc();

    final clipped = <HourlyAvailabilityWindowDTO>[];
    final seenKeys = <String>{};
    for (final list in results) {
      for (final w in list) {
        final effectiveStart =
            w.startAt.isBefore(utcDayStart) ? utcDayStart : w.startAt;
        final effectiveEnd =
            w.endAt.isAfter(utcDayEnd) ? utcDayEnd : w.endAt;
        if (!HourlyBookingPeriodDTO.isValidSameUtcDayRange(
          effectiveStart,
          effectiveEnd,
        )) {
          continue;
        }
        if (effectiveEnd.difference(effectiveStart).inMinutes <
            w.minBookingHours * 60) {
          continue;
        }
        final key =
            '${w.availabilityId}|${effectiveStart.toIso8601String()}|${effectiveEnd.toIso8601String()}';
        if (seenKeys.add(key)) {
          clipped.add(
            HourlyAvailabilityWindowDTO(
              availabilityId: w.availabilityId,
              startAt: effectiveStart,
              endAt: effectiveEnd,
              minBookingHours: w.minBookingHours,
            ),
          );
        }
      }
    }
    clipped.sort((a, b) => a.startAt.compareTo(b.startAt));
    return clipped;
  }

  /// Báo giá tạm tính cho khoảng giờ đặt linh hoạt (`POST /api/photographer/bookings/hourly/quote`).
  Future<Map<String, dynamic>> quoteHourlyBooking(
    HourlyBookingPeriodDTO period,
  ) async {
    try {
      final response = await _apiClient.post(
        '/api/photographer/bookings/hourly/quote',
        body: period.toJson(),
      );
      final json = ApiClient.tryDecodeMap(response);
      if (response.statusCode == 200 && json != null) {
        return {
          'success': true,
          'quote': HourlySpaceQuoteDTO.fromJson(json),
        };
      }
      return {
        'success': false,
        'statusCode': response.statusCode,
        'message': ApiClient.extractErrorMessage(
          response,
          fallback: appTr(
            'Khoảng thời gian đã chọn không khả dụng hoặc chưa đủ số giờ tối thiểu.',
            'The selected time range is unavailable or shorter than the minimum hours.',
          ),
        ),
      };
    } catch (e) {
      if (kDebugMode) print('quoteHourlyBooking API Error: $e');
      return {
        'success': false,
        'message': appTr(
          'Không thể tính báo giá theo giờ: $e',
          'Unable to calculate hourly quote: $e',
        ),
      };
    }
  }

  /// Lấy danh sách Thiết bị của một Space (/api/photographer/spaces/{spaceId}/equipment)
  /// Hỗ trợ truyền `availabilityId` (đặt theo ca cố định) hoặc `hourlyPeriod` (đặt linh hoạt theo giờ).
  Future<PagedResponseDTO<PhotographerEquipmentResponseDTO>?> getEquipmentForSpace({
    required String spaceId,
    String? availabilityId,
    HourlyBookingPeriodDTO? hourlyPeriod,
    int page = 1,
    int pageSize = 20,
  }) async {
    try {
      String queryParams = '?page=$page&pageSize=$pageSize';
      if (availabilityId != null && availabilityId.trim().isNotEmpty) {
        queryParams += '&availabilityId=${availabilityId.trim()}';
      } else if (hourlyPeriod != null) {
        queryParams +=
            '&date=${Uri.encodeQueryComponent(hourlyPeriod.date)}'
            '&startTime=${Uri.encodeQueryComponent(hourlyPeriod.startTime)}'
            '&endTime=${Uri.encodeQueryComponent(hourlyPeriod.endTime)}';
      }

      final response = await _apiClient.get(
        '/api/photographer/spaces/$spaceId/equipment$queryParams',
      );
      if (response.statusCode == 200) {
        final json = jsonDecode(response.body) as Map<String, dynamic>;
        return PagedResponseDTO<PhotographerEquipmentResponseDTO>.fromJson(
          json,
          (item) => PhotographerEquipmentResponseDTO.fromJson(item),
        );
      }
      if (kDebugMode) {
        print(
          'Failed to get space equipment (${response.statusCode}): ${response.body}',
        );
      }
      return null;
    } catch (e) {
      if (kDebugMode) print('getEquipmentForSpace API Error: $e');
      return null;
    }
  }

  /// Lấy danh sách Hóa chất của một Darkroom (/api/photographer/darkrooms/{darkroomId}/chemicals)
  Future<List<DarkroomChemicalResponseDTO>> getDarkroomChemicals(
    String darkroomId,
  ) async {
    try {
      final response = await _apiClient.get(
        '/api/photographer/darkrooms/$darkroomId/chemicals',
      );
      if (response.statusCode == 200) {
        final decoded = jsonDecode(response.body);
        final jsonList = _extractJsonList(decoded);
        return jsonList
            .whereType<Map<String, dynamic>>()
            .map(DarkroomChemicalResponseDTO.fromJson)
            .toList();
      }
      if (kDebugMode) {
        print(
          'Failed to get darkroom chemicals (${response.statusCode}): ${response.body}',
        );
      }
      return [];
    } catch (e) {
      if (kDebugMode) print('getDarkroomChemicals API Error: $e');
      return [];
    }
  }

  /// Gom toàn bộ thiết bị từ các Studio/Darkroom đã tải (gọi /spaces/{id}/equipment, đọc hết các trang).
  /// Thiết bị trùng equipmentId giữa các không gian chỉ xuất hiện một lần.
  Future<List<BookingItem>> getAllEquipmentItems(List<BookingItem> spaces) async {
    final results = await Future.wait(spaces.map((space) => _getAllEquipmentForSpace(space)));
    final seen = <String>{};
    final items = <BookingItem>[];
    for (final list in results) {
      for (final item in list) {
        if (seen.add(item.id)) items.add(item);
      }
    }
    return items;
  }

  Future<List<BookingItem>> _getAllEquipmentForSpace(BookingItem space) async {
    const pageSize = 50;
    final items = <BookingItem>[];
    var page = 1;
    while (true) {
      final result = await getEquipmentForSpace(spaceId: space.id, page: page, pageSize: pageSize);
      if (result == null || result.items.isEmpty) break;
      items.addAll(result.items.map((dto) => BookingItem.fromEquipmentDto(dto, spaceName: space.name)));
      if (items.length >= result.totalCount || result.items.length < pageSize) break;
      page++;
    }
    return items;
  }

  /// Lấy thông tin chi tiết của 1 Thiết bị thuộc Space thông qua API
  /// `GET /api/photographer/spaces/{spaceId}/equipment` (đọc hết các trang nếu cần),
  /// đồng thời trả về danh sách các thiết bị khác trong cùng không gian.
  Future<({
    PhotographerEquipmentResponseDTO? detail,
    List<PhotographerEquipmentResponseDTO> siblings,
  })> getEquipmentDetailForSpace({
    required String spaceId,
    required String equipmentId,
  }) async {
    final normalizedSpaceId = spaceId.trim();
    final normalizedEquipmentId = equipmentId.trim().toLowerCase();
    if (normalizedSpaceId.isEmpty || normalizedEquipmentId.isEmpty) {
      return (detail: null, siblings: <PhotographerEquipmentResponseDTO>[]);
    }

    const pageSize = 50;
    final allItems = <PhotographerEquipmentResponseDTO>[];
    var page = 1;
    while (true) {
      final result = await getEquipmentForSpace(
        spaceId: normalizedSpaceId,
        page: page,
        pageSize: pageSize,
      );
      if (result == null || result.items.isEmpty) break;
      allItems.addAll(result.items);
      if (allItems.length >= result.totalCount ||
          result.items.length < pageSize) {
        break;
      }
      page++;
    }

    PhotographerEquipmentResponseDTO? matched;
    final siblings = <PhotographerEquipmentResponseDTO>[];
    for (final eq in allItems) {
      if (eq.equipmentId.trim().toLowerCase() == normalizedEquipmentId) {
        matched ??= eq;
      } else {
        siblings.add(eq);
      }
    }

    return (detail: matched, siblings: siblings);
  }

  /// Tìm kiếm & lọc danh sách Studio / Phòng tối (GET /api/photographer/spaces/search)
  Future<PagedResponseDTO<PhotographerSpaceDetailResponseDTO>?> searchSpaces({
    String? spaceType,
    String? keyword,
    String? city,
    String? district,
    double? minHourlyRate,
    double? maxHourlyRate,
    int? minCapacity,
    String? styleOrProcess,
    String? sortBy,
    int page = 1,
    int pageSize = 20,
  }) async {
    try {
      final params = <String, String>{
        'page': page.toString(),
        'pageSize': pageSize.toString(),
      };
      if (spaceType != null && spaceType.trim().isNotEmpty) {
        params['spaceType'] = spaceType.trim().toUpperCase();
      }
      if (keyword != null && keyword.trim().isNotEmpty) {
        params['keyword'] = keyword.trim();
      }
      if (city != null && city.trim().isNotEmpty) {
        params['city'] = city.trim();
      }
      if (district != null && district.trim().isNotEmpty) {
        params['district'] = district.trim();
      }
      if (minHourlyRate != null) {
        params['minHourlyRate'] = minHourlyRate.toString();
      }
      if (maxHourlyRate != null) {
        params['maxHourlyRate'] = maxHourlyRate.toString();
      }
      if (minCapacity != null) {
        params['minCapacity'] = minCapacity.toString();
      }
      if (styleOrProcess != null && styleOrProcess.trim().isNotEmpty) {
        params['styleOrProcess'] = styleOrProcess.trim();
      }
      if (sortBy != null && sortBy.trim().isNotEmpty) {
        params['sortBy'] = sortBy.trim();
      }
      final queryString = Uri(queryParameters: params).query;
      final response = await _apiClient.get(
        '/api/photographer/spaces/search?$queryString',
      );
      if (response.statusCode == 200 && response.body.isNotEmpty) {
        final json = jsonDecode(response.body) as Map<String, dynamic>;
        final pageDto =
            PagedResponseDTO<PhotographerSpaceDetailResponseDTO>.fromJson(
          json,
          PhotographerSpaceDetailResponseDTO.fromJson,
        );
        for (final s in pageDto.items) {
          if (s.reviewCount > 0 && s.averageRating > 0) {
            updateCachedSpaceRating(
              s.spaceId,
              s.averageRating,
              reviewCount: s.reviewCount,
            );
          }
        }
        return pageDto;
      }
      if (kDebugMode) {
        print('searchSpaces failed (${response.statusCode}): ${response.body}');
      }
      return null;
    } catch (e) {
      if (kDebugMode) print('searchSpaces API Error: $e');
      return null;
    }
  }

  /// Lấy toàn bộ danh sách Studio / Phòng tối qua GET /api/photographer/spaces/search
  /// (tự động đọc hết các trang nếu totalPages > 1).
  Future<List<PhotographerSpaceDetailResponseDTO>> searchAllSpaces({
    String? spaceType,
    String? keyword,
    String? city,
    String? district,
    double? minHourlyRate,
    double? maxHourlyRate,
    int? minCapacity,
    String? styleOrProcess,
    String? sortBy,
    int pageSize = 50,
    bool throwOnError = false,
  }) async {
    final allItems = <PhotographerSpaceDetailResponseDTO>[];
    final seenIds = <String>{};
    var page = 1;

    while (true) {
      final pageDto = await searchSpaces(
        spaceType: spaceType,
        keyword: keyword,
        city: city,
        district: district,
        minHourlyRate: minHourlyRate,
        maxHourlyRate: maxHourlyRate,
        minCapacity: minCapacity,
        styleOrProcess: styleOrProcess,
        sortBy: sortBy,
        page: page,
        pageSize: pageSize,
      );

      if (pageDto == null) {
        if (page == 1 && throwOnError) {
          throw StateError(
            appTr(
              'Không thể tải danh sách không gian.',
              'Unable to load spaces.',
            ),
          );
        }
        break;
      }

      for (final item in pageDto.items) {
        final key = item.spaceId.trim().toLowerCase();
        if (key.isEmpty || seenIds.add(key)) {
          allItems.add(item);
        }
      }

      final reachedTotalPages =
          pageDto.totalPages > 0 && page >= pageDto.totalPages;
      final reachedTotalCount =
          pageDto.totalCount > 0 && allItems.length >= pageDto.totalCount;
      if (pageDto.items.isEmpty ||
          reachedTotalPages ||
          reachedTotalCount ||
          pageDto.items.length < pageSize) {
        break;
      }
      page++;
    }

    return allItems;
  }

  /// Lấy chi tiết một Studio theo ID (GET /api/photographer/studios/{studioId})
  Future<PhotographerSpaceDetailResponseDTO?> getStudioDetail(
    String studioId,
  ) async {
    final id = studioId.trim();
    if (id.isEmpty) return null;
    try {
      final response = await _apiClient.get('/api/photographer/studios/$id');
      if (response.statusCode == 200 && response.body.isNotEmpty) {
        final json = jsonDecode(response.body) as Map<String, dynamic>;
        final dto = PhotographerSpaceDetailResponseDTO.fromJson(json);
        if (dto.reviewCount > 0 && dto.averageRating > 0) {
          updateCachedSpaceRating(
            dto.spaceId,
            dto.averageRating,
            reviewCount: dto.reviewCount,
          );
        }
        return dto;
      }
      return null;
    } catch (e) {
      if (kDebugMode) print('getStudioDetail API Error: $e');
      return null;
    }
  }

  /// Lấy chi tiết một Phòng tối theo ID (GET /api/photographer/darkrooms/{darkroomId})
  Future<PhotographerSpaceDetailResponseDTO?> getDarkroomDetail(
    String darkroomId,
  ) async {
    final id = darkroomId.trim();
    if (id.isEmpty) return null;
    try {
      final response = await _apiClient.get('/api/photographer/darkrooms/$id');
      if (response.statusCode == 200 && response.body.isNotEmpty) {
        final json = jsonDecode(response.body) as Map<String, dynamic>;
        final dto = PhotographerSpaceDetailResponseDTO.fromJson(json);
        if (dto.reviewCount > 0 && dto.averageRating > 0) {
          updateCachedSpaceRating(
            dto.spaceId,
            dto.averageRating,
            reviewCount: dto.reviewCount,
          );
        }
        return dto;
      }
      return null;
    } catch (e) {
      if (kDebugMode) print('getDarkroomDetail API Error: $e');
      return null;
    }
  }

  /// So sánh từ 2 đến 4 không gian cùng loại (GET /api/photographer/spaces/compare)
  Future<PhotographerSpaceCompareResponseDTO?> compareSpaces({
    required String spaceType,
    required List<String> ids,
  }) async {
    final normalizedType = spaceType.trim().toUpperCase();
    final distinctIds = ids
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toSet()
        .toList();
    if (distinctIds.length < 2 || distinctIds.length > 4) return null;
    try {
      final idParams = distinctIds
          .map((id) => 'ids=${Uri.encodeQueryComponent(id)}')
          .join('&');
      final response = await _apiClient.get(
        '/api/photographer/spaces/compare?spaceType=${Uri.encodeQueryComponent(normalizedType)}&$idParams',
      );
      if (response.statusCode == 200 && response.body.isNotEmpty) {
        final json = jsonDecode(response.body) as Map<String, dynamic>;
        return PhotographerSpaceCompareResponseDTO.fromJson(json);
      }
      if (kDebugMode) {
        print(
          'compareSpaces failed (${response.statusCode}): ${response.body}',
        );
      }
      return null;
    } catch (e) {
      if (kDebugMode) print('compareSpaces API Error: $e');
      return null;
    }
  }

  /// Tìm thông tin Space cha (Studio / Darkroom) theo `spaceId` từ API
  /// GET /api/photographer/studios/{studioId} hoặc GET /api/photographer/darkrooms/{darkroomId}.
  Future<BookingItem?> getSpaceById({
    required String spaceId,
    String? spaceType,
  }) async {
    final normalizedId = spaceId.trim().toLowerCase();
    if (normalizedId.isEmpty) return null;

    final upperType = (spaceType ?? '').trim().toUpperCase();
    if (upperType == 'DARKROOM') {
      final detail = await getDarkroomDetail(spaceId);
      if (detail != null && detail.spaceId.trim().isNotEmpty) {
        return detail.toBookingItem();
      }
      return null;
    }
    if (upperType == 'STUDIO') {
      final detail = await getStudioDetail(spaceId);
      if (detail != null && detail.spaceId.trim().isNotEmpty) {
        return detail.toBookingItem();
      }
      return null;
    }

    final studioDetail = await getStudioDetail(spaceId);
    if (studioDetail != null && studioDetail.spaceId.trim().isNotEmpty) {
      return studioDetail.toBookingItem();
    }
    final darkroomDetail = await getDarkroomDetail(spaceId);
    if (darkroomDetail != null && darkroomDetail.spaceId.trim().isNotEmpty) {
      return darkroomDetail.toBookingItem();
    }
    return null;
  }

  /// Lấy danh sách Hóa chất khả dụng đầy đủ (kèm tồn kho & giá bán) của một Phòng tối (/api/photographer/darkrooms/{darkroomId}/chemicals)
  Future<List<PhotographerAvailableChemicalResponseDTO>>
      getAvailableDarkroomChemicals(
    String darkroomId,
    {bool throwOnError = false}
  ) async {
    try {
      final response = await _apiClient.get(
        '/api/photographer/darkrooms/$darkroomId/chemicals',
      );
      if (response.statusCode == 200) {
        final decoded = jsonDecode(response.body);
        final jsonList = _extractJsonList(decoded);
        return jsonList
            .map((e) => PhotographerAvailableChemicalResponseDTO.fromJson(
                e as Map<String, dynamic>))
            .toList();
      }
      if (kDebugMode) {
        print(
          'Failed to get darkroom chemicals (${response.statusCode}): ${response.body}',
        );
      }
      if (throwOnError) {
        throw StateError(
          appTr(
            'Không thể tải tồn kho hóa chất (HTTP ${response.statusCode}).',
            'Unable to load chemical stock (HTTP ${response.statusCode}).',
          ),
        );
      }
      return [];
    } catch (e) {
      if (kDebugMode) print('getDarkroomChemicals API Error: $e');
      if (throwOnError) rethrow;
      return [];
    }
  }

  /// Lấy danh sách khung giờ trống của một Thiết bị (/api/photographer/equipment/{equipmentId}/availability)
  /// `fromDate` và `toDate` có định dạng 'YYYY-MM-DD'
  Future<List<PhotographerEquipmentAvailabilityResponseDTO>> getEquipmentAvailability({
    required String equipmentId,
    String? fromDate,
    String? toDate,
    bool throwOnError = false,
  }) async {
    try {
      String queryParams = '';
      final utcRange = TimezoneUtils.expandLocalDateRangeToUtcQuery(
        fromDate,
        toDate,
      );
      if (utcRange.fromDate != null && utcRange.toDate != null) {
        queryParams =
            '?fromDate=${utcRange.fromDate}&toDate=${utcRange.toDate}';
      }

      final response = await _apiClient.get(
        '/api/photographer/equipment/$equipmentId/availability$queryParams',
      );

      if (response.statusCode == 200) {
        final decoded = jsonDecode(response.body);
        final jsonList = _extractJsonList(decoded);
        return jsonList
            .map((e) => PhotographerEquipmentAvailabilityResponseDTO.fromJson(
                e as Map<String, dynamic>))
            .toList();
      } else {
        if (kDebugMode) {
          print('Failed to get equipment slots (${response.statusCode}): ${response.body}');
        }
        if (throwOnError) {
          throw StateError(
            appTr(
              'Không thể tải lịch thiết bị (HTTP ${response.statusCode}).',
              'Unable to load equipment availability (HTTP ${response.statusCode}).',
            ),
          );
        }
        return [];
      }
    } catch (e) {
      if (kDebugMode) print('getEquipmentAvailability API Error: $e');
      if (throwOnError) rethrow;
      return [];
    }
  }

  /// Lấy danh sách các Gói dịch vụ Combo đang hoạt động (/api/photographer/service-packages)
  Future<List<PhotographerServicePackageResponseDTO>> getServicePackages() async {
    try {
      final response = await _apiClient.get('/api/photographer/service-packages');
      if (kDebugMode) {
        print('getServicePackages status: ${response.statusCode}');
      }

      if (response.statusCode == 200) {
        final decoded = jsonDecode(response.body);
        final jsonList = _extractJsonList(decoded);
        return jsonList
            .map((e) => PhotographerServicePackageResponseDTO.fromJson(
                e as Map<String, dynamic>))
            .toList();
      }
      throw StateError(
        appTr(
          'Không thể tải gói dịch vụ (HTTP ${response.statusCode}).',
          'Unable to load service packages (HTTP ${response.statusCode}).',
        ),
      );
    } catch (e) {
      if (kDebugMode) print('getServicePackages API Error: $e');
      rethrow;
    }
  }

  /// Lấy chi tiết một Gói dịch vụ Combo theo ID (GET /api/photographer/service-packages/{packageId})
  Future<PhotographerServicePackageResponseDTO?> getServicePackageDetail(
    String packageId,
  ) async {
    final id = packageId.trim();
    if (id.isEmpty) return null;
    try {
      final response = await _apiClient.get(
        '/api/photographer/service-packages/$id',
      );
      if (response.statusCode == 200 && response.body.isNotEmpty) {
        final json = jsonDecode(response.body) as Map<String, dynamic>;
        return PhotographerServicePackageResponseDTO.fromJson(json);
      }
      if (kDebugMode) {
        print(
          'getServicePackageDetail failed (${response.statusCode}): ${response.body}',
        );
      }
      return null;
    } catch (e) {
      if (kDebugMode) print('getServicePackageDetail API Error: $e');
      return null;
    }
  }

  /// Tùy chỉnh thiết bị/hóa chất trong Gói Subscription đã mua
  /// (PUT /api/photographer/package-subscriptions/{subscriptionId}/items)
  Future<Map<String, dynamic>> customizePackageSubscription({
    required String subscriptionId,
    required PhotographerCustomizeSubscriptionRequestDTO request,
  }) async {
    try {
      final response = await _apiClient.put(
        '/api/photographer/package-subscriptions/${subscriptionId.trim()}/items',
        body: request.toJson(),
      );
      final json = ApiClient.tryDecodeMap(response);
      if (response.statusCode == 200 && json != null) {
        final updated = PhotographerPackageSubscriptionResponseDTO.fromJson(
          json,
        );
        AppDataSyncService().notifyChanged(const {
          DataSyncTopic.packages,
          DataSyncTopic.profile,
        });
        return {
          'success': true,
          'subscription': updated,
        };
      }
      return {
        'success': false,
        'statusCode': response.statusCode,
        'message': ApiClient.extractErrorMessage(
          response,
          fallback: appTr(
            'Không thể cập nhật cấu hình gói dịch vụ (Mã lỗi: ${response.statusCode}).',
            'Unable to customize package subscription (Status: ${response.statusCode}).',
          ),
        ),
      };
    } catch (e) {
      if (kDebugMode) print('customizePackageSubscription API Error: $e');
      return {
        'success': false,
        'message': appTr(
          'Lỗi kết nối khi tùy chỉnh gói dịch vụ: $e',
          'Connection error while customizing package subscription: $e',
        ),
      };
    }
  }

  /// Khởi tạo giao dịch mua Gói dịch vụ qua VNPay (/api/photographer/service-packages/{packageId}/purchase)
  Future<Map<String, dynamic>> purchaseServicePackage(String packageId) async {
    try {
      final response = await _apiClient.post(
        '/api/photographer/service-packages/$packageId/purchase',
      );

      Map<String, dynamic> json = {};
      if (response.body.isNotEmpty) {
        try {
          json = jsonDecode(response.body) as Map<String, dynamic>;
        } catch (_) {}
      }

      if (response.statusCode == 200 || response.statusCode == 201) {
        AppDataSyncService().notifyChanged(const {
          DataSyncTopic.packages,
          DataSyncTopic.profile,
        });
        return {
          'success': true,
          'data': json.isNotEmpty
              ? PackagePurchasePaymentResponseDTO.fromJson(json)
              : null,
        };
      } else if (response.statusCode == 401) {
        return {
          'success': false,
          'message': appTr(
            'Phiên đăng nhập hết hạn hoặc bạn không có quyền thực hiện. Vui lòng đăng nhập lại.',
            'Your session has expired or you do not have permission. Please sign in again.',
          ),
        };
      } else if (response.statusCode == 403) {
        return {
          'success': false,
          'message': appTr(
            'Chỉ tài khoản Photographer mới có thể mua gói dịch vụ.',
            'Only Photographer accounts can purchase service packages.',
          ),
        };
      } else if (response.statusCode == 404) {
        return {
          'success': false,
          'message': json['message'] ??
              appTr(
                'Gói dịch vụ không khả dụng hoặc không thể mua.',
                'Service package is unavailable or cannot be purchased.',
              ),
        };
      } else if (response.statusCode == 503) {
        return {
          'success': false,
          'message': json['message'] ??
              appTr(
                'Cổng thanh toán VNPay hiện đang tạm ngưng (503).',
                'VNPay payment gateway is temporarily unavailable (503).',
              ),
        };
      } else {
        return {
          'success': false,
          'message': json['message'] ??
              json['detail'] ??
              json['title'] ??
              appTr(
                'Không thể khởi tạo mua gói dịch vụ (Mã lỗi: ${response.statusCode})',
                'Unable to initiate package purchase (Error code: ${response.statusCode})',
              ),
        };
      }
    } catch (e) {
      if (kDebugMode) print('purchaseServicePackage API Error: $e');
      return {
        'success': false,
        'message': appTr(
          'Đã xảy ra lỗi khi gọi API mua gói dịch vụ: $e',
          'An error occurred while purchasing the service package: $e',
        ),
      };
    }
  }

  /// Lấy danh sách các Gói dịch vụ đã đăng ký của Photographer (/api/photographer/package-subscriptions)
  Future<List<PhotographerPackageSubscriptionResponseDTO>> getPackageSubscriptions() async {
    try {
      final response = await _apiClient.get('/api/photographer/package-subscriptions');
      if (kDebugMode) {
        print('getPackageSubscriptions status: ${response.statusCode}');
      }

      if (response.statusCode == 200) {
        final decoded = jsonDecode(response.body);
        final jsonList = _extractJsonList(decoded);
        return jsonList
            .map((e) => PhotographerPackageSubscriptionResponseDTO.fromJson(
                e as Map<String, dynamic>))
            .toList();
      }
      throw StateError(
        appTr(
          'Không thể tải gói đã đăng ký (HTTP ${response.statusCode}).',
          'Unable to load subscribed packages (HTTP ${response.statusCode}).',
        ),
      );
    } catch (e) {
      if (kDebugMode) print('getPackageSubscriptions API Error: $e');
      rethrow;
    }
  }

  /// Lấy thông tin chi tiết một Gói dịch vụ đã đăng ký (/api/photographer/package-subscriptions/{subscriptionId})
  Future<PhotographerPackageSubscriptionResponseDTO?> getPackageSubscriptionDetail(
      String subscriptionId) async {
    try {
      final response = await _apiClient.get(
        '/api/photographer/package-subscriptions/$subscriptionId',
      );

      if (response.statusCode == 200) {
        final json = jsonDecode(response.body) as Map<String, dynamic>;
        return PhotographerPackageSubscriptionResponseDTO.fromJson(json);
      } else {
        if (kDebugMode) {
          print('Failed to get subscription detail (${response.statusCode}): ${response.body}');
        }
        return null;
      }
    } catch (e) {
      if (kDebugMode) print('getPackageSubscriptionDetail API Error: $e');
      return null;
    }
  }

  /// Tạo đơn đặt lịch sử dụng Gói Subscription đã mua (/api/photographer/bookings)
  Future<Map<String, dynamic>> createPackageBooking({
    required String subscriptionId,
    required List<PackageBookingSegmentRequestDTO> segments,
  }) async {
    final request = BookingCreateRequestDTO.fromSubscription(
      subscriptionId: subscriptionId,
      segments: segments,
    );
    return createBooking(request);
  }

  /// Lấy danh sách các đơn đặt phòng của Photographer hiện tại
  Future<PagedResponseDTO<BookingResponseDTO>?> getMyBookings({
    String? status,
    int page = 1,
    int pageSize = 20,
  }) async {
    try {
      String queryParams = '?page=$page&pageSize=$pageSize';
      if (status != null && status.isNotEmpty) {
        queryParams += '&status=$status';
      }

      final response = await _apiClient.get('/api/photographer/bookings$queryParams');

      if (response.statusCode == 200) {
        final json = jsonDecode(response.body);
        return PagedResponseDTO<BookingResponseDTO>.fromJson(
          json,
              (item) => BookingResponseDTO.fromJson(item),
        );
      } else {
        if (kDebugMode) print('Failed to get bookings: ${response.body}');
        return null;
      }
    } catch (e) {
      if (kDebugMode) print('getMyBookings API Error: $e');
      return null;
    }
  }

  /// Lấy thông tin chi tiết một đơn đặt phòng
  Future<BookingResponseDTO?> getBookingDetail(String bookingId) async {
    try {
      final response = await _apiClient.get('/api/photographer/bookings/$bookingId');

      if (response.statusCode == 200) {
        final json = jsonDecode(response.body);
        return BookingResponseDTO.fromJson(json);
      } else {
        if (kDebugMode) print('Failed to get booking detail: ${response.body}');
        return null;
      }
    } catch (e) {
      if (kDebugMode) print('getBookingDetail API Error: $e');
      return null;
    }
  }

  /// Tạo đơn đặt phòng mới (Photographer)
  Future<Map<String, dynamic>> createBooking(
    BookingCreateRequestDTO request,
  ) async {
    try {
      final response = await _apiClient.post(
        '/api/photographer/bookings',
        body: request.toJson(),
      );

      Map<String, dynamic> json = {};
      if (response.body.isNotEmpty) {
        try {
          json = jsonDecode(response.body) as Map<String, dynamic>;
        } catch (_) {}
      }

      if (response.statusCode == 201 || response.statusCode == 200) {
        final booking =
            json.isNotEmpty ? BookingResponseDTO.fromJson(json) : null;
        if (booking != null && booking.bookingId.isNotEmpty) {
          AppDataSyncService().notifyBookingCreated(booking.bookingId);
        } else {
          AppDataSyncService().notifyChanged(const {
            DataSyncTopic.bookings,
            DataSyncTopic.spaces,
            DataSyncTopic.profile,
          });
        }
        return {'success': true, 'booking': booking};
      } else if (response.statusCode == 401) {
        return {
          'success': false,
          'message': appTr(
            'Phiên đăng nhập hết hạn hoặc bạn không có quyền thực hiện. Vui lòng đăng nhập lại.',
            'Your session has expired or you do not have permission. Please sign in again.',
          ),
        };
      } else {
        return {
          'success': false,
          'message': json['message'] ??
              appTr(
                'Đặt lịch thất bại (Mã lỗi: ${response.statusCode})',
                'Booking failed (Error code: ${response.statusCode})',
              ),
          'outcomeUnknown': response.statusCode >= 500,
        };
      }
    } catch (e) {
      if (kDebugMode) print('createBooking API Error: $e');
      return {
        'success': false,
        'outcomeUnknown': true,
        'message': appTr(
          'Đã xảy ra lỗi khi gọi API: $e',
          'An API error occurred: $e',
        ),
      };
    }
  }

  /// Thanh toán tiền cọc cho đơn đặt phòng (/api/photographer/bookings/{bookingId}/deposit-payment)
  Future<Map<String, dynamic>> payDeposit({
    required String bookingId,
    required String paymentMethod,
  }) async {
    try {
      final response = await _apiClient.post(
        '/api/photographer/bookings/$bookingId/deposit-payment',
        body: {
          'paymentMethod': paymentMethod,
        },
      );

      Map<String, dynamic> json = {};
      if (response.body.isNotEmpty) {
        try {
          json = jsonDecode(response.body) as Map<String, dynamic>;
        } catch (_) {}
      }

      if (response.statusCode == 200) {
        return {
          'success': true,
          'data': json.isNotEmpty ? DepositPaymentResponseDTO.fromJson(json) : null,
        };
      } else if (response.statusCode == 401) {
        return {
          'success': false,
          'message': appTr(
            'Phiên đăng nhập hết hạn hoặc bạn không có quyền thực hiện. Vui lòng đăng nhập lại.',
            'Your session has expired or you do not have permission. Please sign in again.',
          ),
        };
      } else if (response.statusCode == 503) {
        return {
          'success': false,
          'message': appTr(
            'Cổng thanh toán hiện đang tạm ngưng (503). Vui lòng thử lại sau.',
            'Payment gateway is temporarily unavailable (503). Please try again later.',
          ),
        };
      } else {
        return {
          'success': false,
          'message': json['detail'] ??
              json['title'] ??
              json['message'] ??
              appTr(
                'Khởi tạo thanh toán cọc thất bại (Mã lỗi: ${response.statusCode})',
                'Failed to initiate deposit payment (Error code: ${response.statusCode})',
              ),
        };
      }
    } catch (e) {
      if (kDebugMode) print('payDeposit API Error: $e');
      return {
        'success': false,
        'message': appTr(
          'Đã xảy ra lỗi khi gọi API thanh toán cọc: $e',
          'An error occurred while initiating deposit payment: $e',
        ),
      };
    }
  }

  //
  List<dynamic> _extractJsonList(dynamic decoded) {
    if (decoded is List) {
      return decoded;
    }
    if (decoded is Map<String, dynamic>) {
      final candidate = decoded['value'] ?? decoded['items'] ?? decoded['data'];
      if (candidate is List) {
        return candidate;
      }
    }
    throw FormatException(
      appTr(
        'Máy chủ trả về danh sách không hợp lệ.',
        'Server returned an invalid list.',
      ),
    );
  }

  /// Hủy đơn đặt phòng (Photographer)
  Future<Map<String, dynamic>> cancelBooking(String bookingId) async {
    final endpoint = '/api/photographer/bookings/$bookingId/cancel';
    if (kDebugMode) {
      debugPrint('[CANCEL_BOOKING_API] Request PATCH $endpoint');
    }
    try {
      final response = await _apiClient.patch(endpoint);

      if (kDebugMode) {
        debugPrint(
          '[CANCEL_BOOKING_API] Response status=${response.statusCode} | body=${response.body}',
        );
      }

      if (response.statusCode == 200) {
        final decoded = jsonDecode(response.body);
        if (decoded is! Map<String, dynamic>) {
          if (kDebugMode) {
            debugPrint(
              '[CANCEL_BOOKING_API] BE 200 body is not JSON object: ${response.body}',
            );
          }
          return {
            'success': false,
            'source': 'BE',
            'statusCode': response.statusCode,
            'rawBody': response.body,
            'message': appTr(
              'Máy chủ trả về dữ liệu hủy lịch không đúng định dạng.',
              'Server returned improperly formatted cancellation data.',
            ),
          };
        }

        final cancellation = BookingCancellationResponseDTO.fromJson(decoded);
        if (cancellation.bookingId.toLowerCase() != bookingId.toLowerCase() ||
            cancellation.status.toUpperCase() != 'CANCELLED' ||
            decoded['refundAmount'] is! num ||
            decoded['refundStatus'] is! String ||
            decoded['packageUseRestored'] is! bool) {
          if (kDebugMode) {
            debugPrint(
              '[CANCEL_BOOKING_API] BE 200 payload validation failed | '
              'expectedBookingId=$bookingId, actualBookingId=${cancellation.bookingId}, '
              'status=${cancellation.status}, refundAmount=${decoded['refundAmount']}, '
              'refundStatus=${decoded['refundStatus']}, packageUseRestored=${decoded['packageUseRestored']}',
            );
          }
          return {
            'success': false,
            'source': 'BE',
            'statusCode': response.statusCode,
            'rawBody': response.body,
            'message': appTr(
              'Máy chủ trả về thông tin hủy lịch không hợp lệ. Vui lòng kiểm tra lại lịch đặt.',
              'Server returned invalid cancellation details. Please check your bookings again.',
            ),
          };
        }
        AppDataSyncService().notifyChanged(const {
          DataSyncTopic.bookings,
          DataSyncTopic.spaces,
          DataSyncTopic.profile,
        });
        return {'success': true, 'cancellation': cancellation};
      }

      var message = appTr(
        'Không thể hủy lịch đặt (Mã lỗi: ${response.statusCode}).',
        'Unable to cancel booking (Error code: ${response.statusCode}).',
      );
      if (response.body.isNotEmpty) {
        try {
          final decoded = jsonDecode(response.body);
          if (decoded is Map<String, dynamic>) {
            final candidate = decoded['message'] ??
                decoded['Message'] ??
                decoded['detail'] ??
                decoded['title'] ??
                decoded['error'];
            if (candidate != null && candidate.toString().trim().isNotEmpty) {
              message = candidate.toString().trim();
            } else if (decoded['errors'] != null) {
              message = decoded['errors'].toString();
            }
          } else if (decoded is String && decoded.trim().isNotEmpty) {
            message = decoded.trim();
          }
        } catch (parseErr) {
          if (kDebugMode) {
            debugPrint(
              '[CANCEL_BOOKING_API] Non-JSON error body (status=${response.statusCode}): $parseErr | raw=${response.body}',
            );
          }
          message = response.body.trim();
        }
      }

      if (kDebugMode) {
        debugPrint(
          '[CANCEL_BOOKING_API] BE Error | status=${response.statusCode} | message=$message | rawBody=${response.body}',
        );
      }
      return {
        'success': false,
        'source': 'BE',
        'statusCode': response.statusCode,
        'rawBody': response.body,
        'message': message,
      };
    } catch (e, stackTrace) {
      if (kDebugMode) {
        debugPrint('[CANCEL_BOOKING_API] FE Exception: $e\n$stackTrace');
      }
      return {
        'success': false,
        'source': 'FE',
        'error': e.toString(),
        'message': appTr(
          'Lỗi phía ứng dụng khi hủy lịch đặt: $e',
          'Client error while cancelling booking: $e',
        ),
      };
    }
  }
}