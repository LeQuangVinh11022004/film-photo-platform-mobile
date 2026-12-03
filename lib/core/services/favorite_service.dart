import 'package:flutter/foundation.dart';
import '../../features/booking/models/booking_api_models.dart';
import '../network/api_client.dart';

/// Singleton service quản lý danh sách Studio yêu thích thông qua BE API
/// (`/api/photographer/favorites/studios`).
class FavoriteService {
  static final FavoriteService _instance = FavoriteService._internal();
  factory FavoriteService() => _instance;
  FavoriteService._internal();

  final ApiClient _apiClient = ApiClient();

  /// Tập studioId (chữ thường) đang được yêu thích, đồng bộ từ BE API.
  final ValueNotifier<Set<String>> favoriteStudioIds =
      ValueNotifier<Set<String>>(<String>{});
  bool _hasSyncedFavoriteStudios = false;

  /// Kiểm tra Studio có đang được yêu thích không.
  bool isFavorite(String studioId) {
    final key = studioId.trim().toLowerCase();
    if (key.isEmpty) return false;
    return favoriteStudioIds.value.contains(key);
  }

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
      return (success: false, message: 'Mã Studio không hợp lệ.');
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
        fallback: 'Không thể lưu Studio vào danh sách yêu thích.',
      );
      return (success: false, message: message);
    } catch (e) {
      if (kDebugMode) debugPrint('addFavoriteStudio API Error: $e');
      return (
        success: false,
        message: 'Không thể kết nối tới máy chủ. Vui lòng thử lại.',
      );
    }
  }

  /// Xóa Studio khỏi danh sách yêu thích (DELETE /api/photographer/favorites/studios/{studioId})
  Future<({bool success, String? message})> removeFavoriteStudio(
    String studioId,
  ) async {
    final trimmed = studioId.trim();
    if (trimmed.isEmpty) {
      return (success: false, message: 'Mã Studio không hợp lệ.');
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
        fallback: 'Không thể xóa Studio khỏi danh sách yêu thích.',
      );
      return (success: false, message: message);
    } catch (e) {
      if (kDebugMode) debugPrint('removeFavoriteStudio API Error: $e');
      return (
        success: false,
        message: 'Không thể kết nối tới máy chủ. Vui lòng thử lại.',
      );
    }
  }

  /// Toggle yêu thích Studio qua BE API.
  Future<({bool success, bool isFavorite, String? message})>
      toggleFavoriteStudio(String studioId) async {
    final currentlyFav = isFavorite(studioId);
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

  /// Xóa toàn bộ cache danh sách yêu thích trong phiên (khi đăng xuất / đổi tài khoản).
  void clear() {
    _hasSyncedFavoriteStudios = false;
    if (favoriteStudioIds.value.isNotEmpty) {
      favoriteStudioIds.value = <String>{};
    }
  }
}
