import 'dart:convert';
import 'dart:io';

import 'package:film_photography_platform/core/network/api_client.dart';
import 'package:film_photography_platform/core/services/favorite_service.dart';
import 'package:film_photography_platform/features/booking/models/booking_item.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Favorite Studios API', () {
    late HttpServer server;
    late String originalBaseUrl;
    String? originalToken;
    HttpOverrides? originalHttpOverrides;

    final favoriteIdsOnServer = <String>{};
    final favoriteDarkroomIdsOnServer = <String>{};
    final requests = <String>[];

    const studioId = '3fa85f64-5717-4562-b3fc-2c963f66afa6';
    const darkroomId = '7b16e12b-fec3-4897-a57a-02757f9b9143';

    setUpAll(() async {
      originalHttpOverrides = HttpOverrides.current;
      HttpOverrides.global = null;

      server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      originalBaseUrl = ApiClient().baseUrl;
      originalToken = ApiClient().authToken;
      ApiClient().baseUrl = 'http://127.0.0.1:${server.port}';
      ApiClient().setToken('test-token');

      server.listen((request) async {
        requests.add('${request.method} ${request.uri}');
        request.response.headers.contentType = ContentType.json;

        if (request.method == 'GET' &&
            request.uri.path == '/api/photographer/favorites/studios') {
          final items = favoriteIdsOnServer
              .map(
                (id) => {
                  'studioId': id,
                  'providerUserId': '11111111-1111-1111-1111-111111111111',
                  'providerName': 'Saigon Film Lab',
                  'name': 'Analog Light Studio',
                  'description': 'Natural light film studio',
                  'address': '123 Nguyen Hue, Q1',
                  'capacity': 6,
                  'hourlyRate': 320000,
                  'status': 'ACTIVE',
                  'conditionStatus': 'GOOD',
                  'favoritedAt': '2026-12-03T09:53:59.509Z',
                  'images': [
                    {
                      'imageUrl': 'https://cdn.example.test/studio.jpg',
                      'imageType': 'COVER',
                      'caption': 'Main hall',
                    },
                  ],
                },
              )
              .toList();

          request.response.statusCode = 200;
          request.response.write(jsonEncode({
            'items': items,
            'page': int.tryParse(request.uri.queryParameters['page'] ?? '1') ?? 1,
            'pageSize':
                int.tryParse(request.uri.queryParameters['pageSize'] ?? '20') ??
                    20,
            'totalItems': items.length,
            'totalPages': items.isEmpty ? 0 : 1,
          }));
        } else if (request.method == 'PUT' &&
            request.uri.path == '/api/photographer/favorites/studios/$studioId') {
          favoriteIdsOnServer.add(studioId);
          request.response.statusCode = 204;
        } else if (request.method == 'DELETE' &&
            request.uri.path == '/api/photographer/favorites/studios/$studioId') {
          if (favoriteIdsOnServer.remove(studioId)) {
            request.response.statusCode = 204;
          } else {
            request.response.statusCode = 404;
            request.response.write(jsonEncode({
              'title': 'Not Found',
              'detail': 'Studio not found in favorites',
            }));
          }
        } else if (request.method == 'GET' &&
            request.uri.path == '/api/photographer/favorites/darkrooms') {
          final items = favoriteDarkroomIdsOnServer
              .map(
                (id) => {
                  'darkroomId': id,
                  'providerUserId': '22222222-2222-2222-2222-222222222222',
                  'providerName': 'Analog Chemistry Lab',
                  'name': 'B&W Enlarger Darkroom',
                  'description': 'Full darkroom with vertical enlargers',
                  'address': '45 Le Loi, Q1',
                  'capacity': 4,
                  'lengthM': 5.5,
                  'widthM': 4.0,
                  'heightM': 3.2,
                  'supportedProcesses': '["B&W","C-41"]',
                  'lightingConditions': 'Amber & Red Safelight',
                  'ventilationDetails': 'HEPA active exhaust',
                  'acousticDetails': 'Quiet isolated room',
                  'hourlyRate': 220000,
                  'status': 'ACTIVE',
                  'conditionStatus': 'GOOD',
                  'favoritedAt': '2026-12-08T01:00:00.000Z',
                  'images': [
                    {
                      'imageUrl': 'https://cdn.example.test/darkroom.jpg',
                      'imageType': 'COVER',
                      'caption': 'Enlarger station',
                    },
                  ],
                },
              )
              .toList();

          request.response.statusCode = 200;
          request.response.write(jsonEncode({
            'items': items,
            'page': int.tryParse(request.uri.queryParameters['page'] ?? '1') ?? 1,
            'pageSize':
                int.tryParse(request.uri.queryParameters['pageSize'] ?? '20') ??
                    20,
            'totalItems': items.length,
            'totalPages': items.isEmpty ? 0 : 1,
          }));
        } else if (request.method == 'PUT' &&
            request.uri.path ==
                '/api/photographer/favorites/darkrooms/$darkroomId') {
          favoriteDarkroomIdsOnServer.add(darkroomId);
          request.response.statusCode = 204;
        } else if (request.method == 'DELETE' &&
            request.uri.path ==
                '/api/photographer/favorites/darkrooms/$darkroomId') {
          if (favoriteDarkroomIdsOnServer.remove(darkroomId)) {
            request.response.statusCode = 204;
          } else {
            request.response.statusCode = 404;
            request.response.write(jsonEncode({
              'title': 'Not Found',
              'detail': 'Darkroom not found in favorites',
            }));
          }
        } else {
          request.response.statusCode = 404;
          request.response.write(jsonEncode({'detail': 'Not found'}));
        }

        await request.response.close();
      });
    });

    setUp(() {
      favoriteIdsOnServer.clear();
      favoriteDarkroomIdsOnServer.clear();
      requests.clear();
      FavoriteService().clear();
      ApiClient().setToken('test-token');
    });

    tearDownAll(() async {
      FavoriteService().clear();
      ApiClient().baseUrl = originalBaseUrl;
      ApiClient().setToken(originalToken);
      HttpOverrides.global = originalHttpOverrides;
      await server.close(force: true);
    });

    test('PUT adds favorite, GET returns paged DTOs, DELETE removes favorite',
        () async {
      final api = FavoriteService();

      expect(api.isFavorite(studioId), isFalse);

      final addRes = await api.toggleFavoriteStudio(studioId);
      expect(addRes.success, isTrue);
      expect(addRes.isFavorite, isTrue);
      expect(api.isFavorite(studioId), isTrue);
      expect(
        requests.last,
        'PUT /api/photographer/favorites/studios/$studioId',
      );

      final paged = await api.getFavoriteStudios(page: 1, pageSize: 20);
      expect(paged, isNotNull);
      expect(paged!.totalCount, 1);
      expect(paged.items.length, 1);
      expect(paged.items.first.studioId, studioId);
      expect(paged.items.first.name, 'Analog Light Studio');
      final bookingItem = paged.items.first.toBookingItem();
      expect(bookingItem.category, BookingCategory.studio);
      expect(bookingItem.pricePerHour, 320000);
      expect(bookingItem.imageUrl, 'https://cdn.example.test/studio.jpg');

      final removeRes = await api.toggleFavoriteStudio(studioId);
      expect(removeRes.success, isTrue);
      expect(removeRes.isFavorite, isFalse);
      expect(api.isFavorite(studioId), isFalse);
      expect(
        requests.last,
        'DELETE /api/photographer/favorites/studios/$studioId',
      );
    });

    test('Darkroom favorites PUT, GET, DELETE and unified toggleFavoriteSpace work accurately',
        () async {
      final api = FavoriteService();
      final darkroomCardItem = BookingItem(
        id: darkroomId,
        name: 'B&W Enlarger Darkroom',
        category: BookingCategory.darkroom,
        location: '45 Le Loi, Q1',
        pricePerHour: 220000,
        rating: 4.9,
        imageUrl: 'https://cdn.example.test/darkroom.jpg',
        description: 'Darkroom',
        amenities: const ['Enlarger'],
        previewImages: const ['https://cdn.example.test/darkroom.jpg'],
      );

      expect(
        api.isFavorite(darkroomId, category: BookingCategory.darkroom),
        isFalse,
      );

      final addRes = await api.toggleFavoriteSpace(darkroomCardItem);
      expect(addRes.success, isTrue);
      expect(addRes.isFavorite, isTrue);
      expect(
        api.isFavorite(darkroomId, category: BookingCategory.darkroom),
        isTrue,
      );
      expect(api.favoriteSpaceIds.value.contains(darkroomId), isTrue);
      expect(
        requests.last,
        'PUT /api/photographer/favorites/darkrooms/$darkroomId',
      );

      final paged = await api.getFavoriteDarkrooms(page: 1, pageSize: 20);
      expect(paged, isNotNull);
      expect(paged!.totalCount, 1);
      expect(paged.items.length, 1);
      final dto = paged.items.first;
      expect(dto.darkroomId, darkroomId);
      expect(dto.lengthM, 5.5);
      expect(dto.lightingConditions, 'Amber & Red Safelight');

      final mappedItem = dto.toBookingItem();
      expect(mappedItem.category, BookingCategory.darkroom);
      expect(mappedItem.pricePerHour, 220000);
      expect(mappedItem.lengthM, 5.5);
      expect(mappedItem.amenities, containsAll(['B&W', 'C-41']));

      final removeRes = await api.removeFavoriteSpace(mappedItem);
      expect(removeRes.success, isTrue);
      expect(
        api.isFavorite(darkroomId, category: BookingCategory.darkroom),
        isFalse,
      );
      expect(api.favoriteSpaceIds.value.contains(darkroomId), isFalse);
      expect(
        requests.last,
        'DELETE /api/photographer/favorites/darkrooms/$darkroomId',
      );
    });
  });
}
