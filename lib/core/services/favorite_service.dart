import 'package:film_photography_platform/core/localization/app_locale.dart';
import 'package:flutter/foundation.dart';
import '../../features/booking/models/booking_api_models.dart';
import '../../features/booking/models/booking_item.dart';
import '../network/api_client.dart';

/// Singleton service quản lý danh sách Studio & Phòng tối yêu thích thông qua BE API:
/// - `/api/photographer/favorites/studios`
/// - `/api/photographer/favorites/darkrooms`
class FavoriteService {
  static final FavoriteService _instance = FavoriteService._internal();
  factory FavoriteService() => _instance;
  FavoriteService._internal() {
    favoriteStudioIds.addListener(_syncCombinedSpaceIds);
    favoriteDarkroomIds.addListener(_syncCombinedSpaceIds);
  }

  final ApiClient _apiClient = ApiClient();

  /// Tập studioId (chữ thường) đang được yêu thích, đồng bộ từ BE API.
  final ValueNotifier<Set<String>> favoriteStudioIds =
      ValueNotifier<Set<String>>(<String>{});

  /// Tập darkroomId (chữ thường) đang được yêu thích, đồng bộ từ BE API.
  final ValueNotifier<Set<String>> favoriteDarkroomIds =
      ValueNotifier<Set<String>>(<String>{});

  /// Hợp của cả Studio & Phòng tối yêu thích để UI tự động rebuild khi 1 trong 2 thay đổi.
  final ValueNotifier<Set<String>> favoriteSpaceIds =
      ValueNotifier<Set<String>>(<String>{});

  bool _hasSyncedFavoriteStudios = false;
  bool _hasSyncedFavoriteDarkrooms = false;

  void _syncCombinedSpaceIds() {
    final combined = <String>{
      ...favoriteStudioIds.value,
      ...favoriteDarkroomIds.value,
    };
    if (!setEquals(favoriteSpaceIds.value, combined)) {
      favoriteSpaceIds.value = combined;
    }
  }

  /// Kiểm tra Studio có đang được yêu thích không.
  bool isFavoriteStudio(String studioId) {
    final key = studioId.trim().toLowerCase();
    if (key.isEmpty) return false;
    return favoriteStudioIds.value.contains(key);
  }

  /// Kiểm tra Phòng tối có đang được yêu thích không.
  bool isFavoriteDarkroom(String darkroomId) {
    final key = darkroomId.trim().toLowerCase();
    if (key.isEmpty) return false;
    return favoriteDarkroomIds.value.contains(key);
  }

  /// Kiểm tra Không gian (Studio hoặc Phòng tối) có đang được yêu thích không.
  bool isFavorite(String spaceId, {BookingCategory? category}) {
    final key = spaceId.trim().toLowerCase();
    if (key.isEmpty) return false;
    if (category == BookingCategory.darkroom) {
      return favoriteDarkroomIds.value.contains(key);
    }
    if (category == BookingCategory.studio) {
      return favoriteStudioIds.value.contains(key);
    }
    return favoriteStudioIds.value.contains(key) ||
        favoriteDarkroomIds.value.contains(key);
  }

  // ==================== FAVORITE STUDIOS ====================

  /// Lấy danh sách Studio yêu thích (GET /api/photographer/favorites/studios)
  Future<PagedResponseDTO<FavoriteStudioResponseDTO>?> getFavoriteStudios({
    int page = 1,
    int pageSize = 20,
  }) async {
    try {
      final response = await _apiClient.get(
        '/api/photographer/favorites/studios?page=$page&pageSize=$pageSize',
      );
      if (response.statusCode == 200) {
        final decoded = ApiClient.tryDecodeMap(response);
        if (decoded == null) return null;
        final paged = PagedResponseDTO<FavoriteStudioResponseDTO>.fromJson(
          decoded,
          FavoriteStudioResponseDTO.fromJson,
        );
        final fetchedIds = paged.items
            .map((e) => e.studioId.trim().toLowerCase())
            .where((id) => id.isNotEmpty)
            .toSet();
        if (page == 1 &&
            (paged.totalCount <= paged.items.length ||
                paged.items.length < pageSize)) {
          favoriteStudioIds.value = fetchedIds;
          _hasSyncedFavoriteStudios = true;
        } else if (fetchedIds.isNotEmpty) {
          favoriteStudioIds.value = {...favoriteStudioIds.value, ...fetchedIds};
        }
        return paged;
      }
      if (kDebugMode) {
        debugPrint(
          'getFavoriteStudios failed (${response.statusCode}): ${response.body}',
        );
      }
      return null;
    } catch (e) {
      if (kDebugMode) debugPrint('getFavoriteStudios API Error: $e');
      return null;
    }
  }

  /// Đồng bộ tập studioId yêu thích từ BE (chỉ gọi khi có auth token).
  Future<Set<String>> syncFavoriteStudioIds({bool forceRefresh = false}) async {
    final token = _apiClient.authToken;
    if (token == null || token.trim().isEmpty) {
      return favoriteStudioIds.value;
    }
    if (_hasSyncedFavoriteStudios && !forceRefresh) {
      return favoriteStudioIds.value;
    }

    final collected = <String>{};
    const pageSize = 50;
    var page = 1;
    var loadedAny = false;

    while (page <= 10) {
      final res = await getFavoriteStudios(page: page, pageSize: pageSize);
      if (res == null) break;
      loadedAny = true;
      for (final item in res.items) {
        final id = item.studioId.trim().toLowerCase();
        if (id.isNotEmpty) collected.add(id);
      }
      if (res.items.length < pageSize ||
          (res.totalCount > 0 && collected.length >= res.totalCount)) {
        break;
      }
      page++;
    }

    if (loadedAny) {
      _hasSyncedFavoriteStudios = true;
      favoriteStudioIds.value = collected;
    }
    return favoriteStudioIds.value;
  }

  /// Thêm Studio vào danh sách yêu thích (PUT /api/photographer/favorites/studios/{studioId})
  Future<({bool success, String? message})> addFavoriteStudio(
    String studioId,
  ) async {
    final trimmed = studioId.trim();
    if (trimmed.isEmpty) {
      return (
        success: false,
        message: appTr('Mã Studio không hợp lệ.', 'Invalid Studio ID.'),
      );
    }
    try {
      final response = await _apiClient.put(
        '/api/photographer/favorites/studios/$trimmed',
      );
      if (response.statusCode == 204 ||
          response.statusCode == 200 ||
          response.statusCode == 201) {
        favoriteStudioIds.value = {
          ...favoriteStudioIds.value,
          trimmed.toLowerCase(),
        };
        return (success: true, message: null);
      }
      final message = ApiClient.extractErrorMessage(
        response,
        fallback: appTr(
          'Không thể lưu Studio vào danh sách yêu thích.',
          'Unable to save Studio to favorites.',
        ),
      );
      return (success: false, message: message);
    } catch (e) {
      if (kDebugMode) debugPrint('addFavoriteStudio API Error: $e');
      return (
        success: false,
        message: appTr(
          'Không thể kết nối tới máy chủ. Vui lòng thử lại.',
          'Could not connect to server. Please try again.',
        ),
      );
    }
  }

  /// Xóa Studio khỏi danh sách yêu thích (DELETE /api/photographer/favorites/studios/{studioId})
  Future<({bool success, String? message})> removeFavoriteStudio(
    String studioId,
  ) async {
    final trimmed = studioId.trim();
    if (trimmed.isEmpty) {
      return (
        success: false,
        message: appTr('Mã Studio không hợp lệ.', 'Invalid Studio ID.'),
      );
    }
    try {
      final response = await _apiClient.delete(
        '/api/photographer/favorites/studios/$trimmed',
      );
      if (response.statusCode == 204 || response.statusCode == 200) {
        final next = {...favoriteStudioIds.value}
          ..remove(trimmed.toLowerCase());
        favoriteStudioIds.value = next;
        return (success: true, message: null);
      }
      final message = ApiClient.extractErrorMessage(
        response,
        fallback: appTr(
          'Không thể xóa Studio khỏi danh sách yêu thích.',
          'Unable to remove Studio from favorites.',
        ),
      );
      return (success: false, message: message);
    } catch (e) {
      if (kDebugMode) debugPrint('removeFavoriteStudio API Error: $e');
      return (
        success: false,
        message: appTr(
          'Không thể kết nối tới máy chủ. Vui lòng thử lại.',
          'Could not connect to server. Please try again.',
        ),
      );
    }
  }

  /// Toggle yêu thích Studio qua BE API.
  Future<({bool success, bool isFavorite, String? message})>
      toggleFavoriteStudio(String studioId) async {
    final currentlyFav = isFavoriteStudio(studioId);
    if (currentlyFav) {
      final res = await removeFavoriteStudio(studioId);
      return (
        success: res.success,
        isFavorite: res.success ? false : true,
        message: res.message,
      );
    } else {
      final res = await addFavoriteStudio(studioId);
      return (
        success: res.success,
        isFavorite: res.success ? true : false,
        message: res.message,
      );
    }
  }

  // ==================== FAVORITE DARKROOMS ====================

  /// Lấy danh sách Phòng tối yêu thích (GET /api/photographer/favorites/darkrooms)
  Future<PagedResponseDTO<FavoriteDarkroomResponseDTO>?> getFavoriteDarkrooms({
    int page = 1,
    int pageSize = 20,
  }) async {
    try {
      final response = await _apiClient.get(
        '/api/photographer/favorites/darkrooms?page=$page&pageSize=$pageSize',
      );
      if (response.statusCode == 200) {
        final decoded = ApiClient.tryDecodeMap(response);
        if (decoded == null) return null;
        final paged = PagedResponseDTO<FavoriteDarkroomResponseDTO>.fromJson(
          decoded,
          FavoriteDarkroomResponseDTO.fromJson,
        );
        final fetchedIds = paged.items
            .map((e) => e.darkroomId.trim().toLowerCase())
            .where((id) => id.isNotEmpty)
            .toSet();
        if (page == 1 &&
            (paged.totalCount <= paged.items.length ||
                paged.items.length < pageSize)) {
          favoriteDarkroomIds.value = fetchedIds;
          _hasSyncedFavoriteDarkrooms = true;
        } else if (fetchedIds.isNotEmpty) {
          favoriteDarkroomIds.value = {
            ...favoriteDarkroomIds.value,
            ...fetchedIds,
          };
        }
        return paged;
      }
      if (kDebugMode) {
        debugPrint(
          'getFavoriteDarkrooms failed (${response.statusCode}): ${response.body}',
        );
      }
      return null;
    } catch (e) {
      if (kDebugMode) debugPrint('getFavoriteDarkrooms API Error: $e');
      return null;
    }
  }

  /// Đồng bộ tập darkroomId yêu thích từ BE (chỉ gọi khi có auth token).
  Future<Set<String>> syncFavoriteDarkroomIds({
    bool forceRefresh = false,
  }) async {
    final token = _apiClient.authToken;
    if (token == null || token.trim().isEmpty) {
      return favoriteDarkroomIds.value;
    }
    if (_hasSyncedFavoriteDarkrooms && !forceRefresh) {
      return favoriteDarkroomIds.value;
    }

    final collected = <String>{};
    const pageSize = 50;
    var page = 1;
    var loadedAny = false;

    while (page <= 10) {
      final res = await getFavoriteDarkrooms(page: page, pageSize: pageSize);
      if (res == null) break;
      loadedAny = true;
      for (final item in res.items) {
        final id = item.darkroomId.trim().toLowerCase();
        if (id.isNotEmpty) collected.add(id);
      }
      if (res.items.length < pageSize ||
          (res.totalCount > 0 && collected.length >= res.totalCount)) {
        break;
      }
      page++;
    }

    if (loadedAny) {
      _hasSyncedFavoriteDarkrooms = true;
      favoriteDarkroomIds.value = collected;
    }
    return favoriteDarkroomIds.value;
  }

  /// Đồng bộ đồng thời cả Studio & Phòng tối yêu thích từ BE.
  Future<Set<String>> syncAllFavoriteSpaceIds({
    bool forceRefresh = false,
  }) async {
    await Future.wait([
      syncFavoriteStudioIds(forceRefresh: forceRefresh),
      syncFavoriteDarkroomIds(forceRefresh: forceRefresh),
    ]);
    return favoriteSpaceIds.value;
  }

  /// Thêm Phòng tối vào danh sách yêu thích (PUT /api/photographer/favorites/darkrooms/{darkroomId})
  Future<({bool success, String? message})> addFavoriteDarkroom(
    String darkroomId,
  ) async {
    final trimmed = darkroomId.trim();
    if (trimmed.isEmpty) {
      return (
        success: false,
        message: appTr('Mã Phòng tối không hợp lệ.', 'Invalid Darkroom ID.'),
      );
    }
    try {
      final response = await _apiClient.put(
        '/api/photographer/favorites/darkrooms/$trimmed',
      );
      if (response.statusCode == 204 ||
          response.statusCode == 200 ||
          response.statusCode == 201) {
        favoriteDarkroomIds.value = {
          ...favoriteDarkroomIds.value,
          trimmed.toLowerCase(),
        };
        return (success: true, message: null);
      }
      final message = ApiClient.extractErrorMessage(
        response,
        fallback: appTr(
          'Không thể lưu Phòng tối vào danh sách yêu thích.',
          'Unable to save Darkroom to favorites.',
        ),
      );
      return (success: false, message: message);
    } catch (e) {
      if (kDebugMode) debugPrint('addFavoriteDarkroom API Error: $e');
      return (
        success: false,
        message: appTr(
          'Không thể kết nối tới máy chủ. Vui lòng thử lại.',
          'Could not connect to server. Please try again.',
        ),
      );
    }
  }

  /// Xóa Phòng tối khỏi danh sách yêu thích (DELETE /api/photographer/favorites/darkrooms/{darkroomId})
  Future<({bool success, String? message})> removeFavoriteDarkroom(
    String darkroomId,
  ) async {
    final trimmed = darkroomId.trim();
    if (trimmed.isEmpty) {
      return (
        success: false,
        message: appTr('Mã Phòng tối không hợp lệ.', 'Invalid Darkroom ID.'),
      );
    }
    try {
      final response = await _apiClient.delete(
        '/api/photographer/favorites/darkrooms/$trimmed',
      );
      if (response.statusCode == 204 || response.statusCode == 200) {
        final next = {...favoriteDarkroomIds.value}
          ..remove(trimmed.toLowerCase());
        favoriteDarkroomIds.value = next;
        return (success: true, message: null);
      }
      final message = ApiClient.extractErrorMessage(
        response,
        fallback: appTr(
          'Không thể xóa Phòng tối khỏi danh sách yêu thích.',
          'Unable to remove Darkroom from favorites.',
        ),
      );
      return (success: false, message: message);
    } catch (e) {
      if (kDebugMode) debugPrint('removeFavoriteDarkroom API Error: $e');
      return (
        success: false,
        message: appTr(
          'Không thể kết nối tới máy chủ. Vui lòng thử lại.',
          'Could not connect to server. Please try again.',
        ),
      );
    }
  }

  /// Toggle yêu thích Phòng tối qua BE API.
  Future<({bool success, bool isFavorite, String? message})>
      toggleFavoriteDarkroom(String darkroomId) async {
    final currentlyFav = isFavoriteDarkroom(darkroomId);
    if (currentlyFav) {
      final res = await removeFavoriteDarkroom(darkroomId);
      return (
        success: res.success,
        isFavorite: res.success ? false : true,
        message: res.message,
      );
    } else {
      final res = await addFavoriteDarkroom(darkroomId);
      return (
        success: res.success,
        isFavorite: res.success ? true : false,
        message: res.message,
      );
    }
  }

  // ==================== UNIFIED SPACE HELPERS ====================

  /// Tự động gọi endpoint Studio hoặc Phòng tối dựa theo `item.category`.
  Future<({bool success, bool isFavorite, String? message})>
      toggleFavoriteSpace(BookingItem item) {
    if (item.category == BookingCategory.darkroom) {
      return toggleFavoriteDarkroom(item.id);
    }
    return toggleFavoriteStudio(item.id);
  }

  /// Tự động xóa yêu thích Studio hoặc Phòng tối dựa theo `item.category`.
  Future<({bool success, String? message})> removeFavoriteSpace(
    BookingItem item,
  ) {
    if (item.category == BookingCategory.darkroom) {
      return removeFavoriteDarkroom(item.id);
    }
    return removeFavoriteStudio(item.id);
  }

  /// Xóa toàn bộ cache danh sách yêu thích trong phiên (khi đăng xuất / đổi tài khoản).
  void clear() {
    _hasSyncedFavoriteStudios = false;
    _hasSyncedFavoriteDarkrooms = false;
    if (favoriteStudioIds.value.isNotEmpty) {
      favoriteStudioIds.value = <String>{};
    }
    if (favoriteDarkroomIds.value.isNotEmpty) {
      favoriteDarkroomIds.value = <String>{};
    }
    if (favoriteSpaceIds.value.isNotEmpty) {
      favoriteSpaceIds.value = <String>{};
    }
  }
}
