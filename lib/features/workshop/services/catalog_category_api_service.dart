import 'dart:convert';
import 'package:flutter/foundation.dart';
import '../../../core/network/api_client.dart';
import '../../../core/utils/timezone_utils.dart';
import '../../booking/models/booking_api_models.dart';

class CatalogCategoryDTO {
  final String categoryId;
  final String categoryType; // ARTICLE, WORKSHOP, EQUIPMENT, CHEMICAL
  final String slug;
  final String name;
  final String? description;
  final int displayOrder;
  final String status;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  const CatalogCategoryDTO({
    required this.categoryId,
    required this.categoryType,
    required this.slug,
    required this.name,
    this.description,
    this.displayOrder = 0,
    this.status = 'ACTIVE',
    this.createdAt,
    this.updatedAt,
  });

  factory CatalogCategoryDTO.fromJson(Map<String, dynamic> json) {
    return CatalogCategoryDTO(
      categoryId: json['categoryId']?.toString() ?? '',
      categoryType: json['categoryType']?.toString() ?? '',
      slug: json['slug']?.toString() ?? '',
      name: json['name']?.toString() ?? '',
      description: json['description']?.toString(),
      displayOrder: (json['displayOrder'] as num?)?.toInt() ?? 0,
      status: json['status']?.toString() ?? 'ACTIVE',
      createdAt: TimezoneUtils.parseUtcIsoDate(json['createdAt']?.toString()),
      updatedAt: TimezoneUtils.parseUtcIsoDate(json['updatedAt']?.toString()),
    );
  }
}

/// Service gọi GET /api/catalog/categories (dành cho PROVIDER & EXPERT)
class CatalogCategoryApiService {
  static final CatalogCategoryApiService _instance =
      CatalogCategoryApiService._internal();
  factory CatalogCategoryApiService() => _instance;
  CatalogCategoryApiService._internal();

  final ApiClient _apiClient = ApiClient();

  /// GET /api/catalog/categories?type=ARTICLE|WORKSHOP|EQUIPMENT|CHEMICAL&page=1&pageSize=100
  Future<List<CatalogCategoryDTO>> getCategories({
    String? type,
    String? keyword,
    int page = 1,
    int pageSize = 100,
  }) async {
    try {
      final params = <String, String>{
        'page': '$page',
        'pageSize': '$pageSize',
      };
      if (type != null && type.trim().isNotEmpty) {
        params['type'] = type.trim().toUpperCase();
      }
      if (keyword != null && keyword.trim().isNotEmpty) {
        params['keyword'] = keyword.trim();
      }
      final query = Uri(queryParameters: params).query;
      final response = await _apiClient.get('/api/catalog/categories?$query');
      if (response.statusCode == 200 && response.body.isNotEmpty) {
        final decoded = jsonDecode(response.body);
        if (decoded is Map<String, dynamic>) {
          final paged = PagedResponseDTO<CatalogCategoryDTO>.fromJson(
            decoded,
            CatalogCategoryDTO.fromJson,
          );
          final items = List<CatalogCategoryDTO>.from(paged.items)
            ..sort((a, b) {
              final orderCmp = a.displayOrder.compareTo(b.displayOrder);
              return orderCmp != 0 ? orderCmp : a.name.compareTo(b.name);
            });
          return items;
        }
      }
      return const [];
    } catch (e) {
      if (kDebugMode) print('getCategories error: $e');
      return const [];
    }
  }
}
