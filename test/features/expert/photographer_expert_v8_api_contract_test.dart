import 'dart:convert';
import 'dart:io';

import 'package:film_photography_platform/core/network/api_client.dart';
import 'package:film_photography_platform/features/booking/models/booking_api_models.dart';
import 'package:film_photography_platform/features/booking/models/booking_item.dart';
import 'package:film_photography_platform/features/booking/models/review_api_models.dart';
import 'package:film_photography_platform/features/booking/services/review_api_service.dart';
import 'package:film_photography_platform/features/profile/services/account_api_service.dart';
import 'package:film_photography_platform/features/workshop/models/article_api_models.dart';
import 'package:film_photography_platform/features/workshop/models/workshop_api_models.dart';
import 'package:film_photography_platform/features/workshop/services/article_api_service.dart';
import 'package:film_photography_platform/features/workshop/services/workshop_api_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker/image_picker.dart';

void main() {
  late HttpServer server;

  setUpAll(() async {
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    ApiClient().baseUrl = 'http://${server.address.address}:${server.port}';
    ApiClient().setToken('v9-test-token');

    server.listen((HttpRequest req) async {
      final path = req.uri.path;
      final method = req.method;
      final rawBody = await utf8.decoder.bind(req).join();
      req.response.headers.contentType = ContentType.json;

      if (method == 'GET' && path == '/api/expert/profile') {
        req.response
          ..statusCode = 200
          ..write(jsonEncode({
            'userId': '00000000-0000-0000-0000-000000000099',
            'fullName': 'Lê Quang Vinh - Film Expert',
            'username': 'VinhExpert',
            'email': 'vinhexpert.analog@gmail.com',
            'phone': '0909123456',
            'avatarUrl': '/uploads/avatars/vinhexpert.jpg',
            'bio': 'Chuyên gia tráng rọi phòng tối B&W D-76 & đo sáng Zone System.',
            'location': 'Quận 1, TP. Hồ Chí Minh',
            'expertise': 'Darkroom Developing, Zone System, Medium Format 120',
            'status': 'ACTIVE',
            'createdAt': '2026-12-18T01:00:00Z',
            'updatedAt': '2026-12-18T02:00:00Z',
          }));
      } else if (method == 'PUT' && path == '/api/expert/profile') {
        final body = jsonDecode(rawBody) as Map<String, dynamic>;
        req.response
          ..statusCode = 200
          ..write(jsonEncode({
            'userId': '00000000-0000-0000-0000-000000000099',
            'fullName': body['fullName'],
            'username': body['username'],
            'email': 'vinhexpert.analog@gmail.com',
            'phone': body['phone'],
            'avatarUrl': '/uploads/avatars/vinhexpert.jpg',
            'bio': body['bio'],
            'location': body['location'],
            'expertise': body['expertise'],
            'status': 'ACTIVE',
          }));
      } else if (method == 'PUT' && path == '/api/expert/profile/password') {
        req.response.statusCode = 204;
      } else if (method == 'POST' &&
          path == '/api/expert/articles/cover-image/upload') {
        req.response
          ..statusCode = 201
          ..write(jsonEncode({
            'coverImageUrl': '/uploads/articles/ilford-hp5-cover.jpg',
          }));
      } else if (method == 'POST' && path == '/api/expert/articles') {
        final body = jsonDecode(rawBody) as Map<String, dynamic>;
        req.response
          ..statusCode = 201
          ..write(jsonEncode({
            'articleId': '00000000-0000-0000-0000-000000000601',
            'expertUserId': '00000000-0000-0000-0000-000000000099',
            'expertName': 'Lê Quang Vinh - Film Expert',
            'expertExpertise': 'Darkroom Developing',
            'title': body['title'],
            'summary': body['summary'],
            'content': body['content'],
            'coverImageUrl': body['coverImageUrl'] ?? '',
            'category': body['category'],
            'status': body['publishImmediately'] == true ? 'PUBLISHED' : 'DRAFT',
            'createdAt': '2026-12-18T03:00:00Z',
          }));
      } else if (method == 'GET' &&
          (path == '/api/articles' || path == '/api/expert/articles')) {
        req.response
          ..statusCode = 200
          ..write(jsonEncode({
            'page': 1,
            'pageSize': 20,
            'totalCount': 1,
            'totalPages': 1,
            'items': [
              {
                'articleId': '00000000-0000-0000-0000-000000000601',
                'expertUserId': '00000000-0000-0000-0000-000000000099',
                'expertName': 'Lê Quang Vinh - Film Expert',
                'title': 'Cẩm nang Push Ilford HP5 Plus lên ISO 1600 với D-76',
                'summary': 'Kiểm soát hạt film và độ tương phản vùng tối.',
                'content': 'Pha D-76 tỷ lệ 1+1 ở 20°C trong 13 phút...',
                'coverImageUrl': '/uploads/articles/ilford-hp5-cover.jpg',
                'category': 'Phòng tối & Hóa chất',
                'status': 'PUBLISHED',
                'createdAt': '2026-12-18T03:00:00Z',
              }
            ],
          }));
      } else if (method == 'PATCH' &&
          path ==
              '/api/expert/articles/00000000-0000-0000-0000-000000000601/status') {
        final body = jsonDecode(rawBody) as Map<String, dynamic>;
        req.response
          ..statusCode = 200
          ..write(jsonEncode({
            'articleId': '00000000-0000-0000-0000-000000000601',
            'expertUserId': '00000000-0000-0000-0000-000000000099',
            'expertName': 'Lê Quang Vinh - Film Expert',
            'title': 'Cẩm nang Push Ilford HP5 Plus lên ISO 1600 với D-76',
            'content': 'Pha D-76 tỷ lệ 1+1 ở 20°C trong 13 phút...',
            'status': body['status'],
            'createdAt': '2026-12-18T03:00:00Z',
          }));
      } else if (method == 'DELETE' &&
          path == '/api/expert/articles/00000000-0000-0000-0000-000000000601') {
        req.response.statusCode = 204;
      } else if (method == 'POST' &&
          path == '/api/expert/workshops/cover-image/upload') {
        req.response
          ..statusCode = 201
          ..write(jsonEncode({
            'coverImageUrl': '/uploads/workshops/darkroom-workshop.jpg',
          }));
      } else if (method == 'POST' && path == '/api/expert/equipment-reviews') {
        final body = jsonDecode(rawBody) as Map<String, dynamic>;
        req.response
          ..statusCode = 201
          ..write(jsonEncode({
            'reviewId': '00000000-0000-0000-0000-000000000701',
            'equipmentUnitId': body['equipmentUnitId'],
            'equipmentId': '40000000-0000-0000-0000-000000000001',
            'equipmentName': 'Leica M6 TTL 0.72x',
            'reviewerUserId': '00000000-0000-0000-0000-000000000099',
            'reviewerName': 'Lê Quang Vinh - Film Expert',
            'reviewerRole': 'EXPERT',
            'rating': body['rating'],
            'comment': body['comment'],
            'isExpertReview': true,
            'createdAt': '2026-12-18T04:00:00Z',
          }));
      } else if (method == 'GET' &&
          path ==
              '/api/expert/equipment-reviews/units/41000000-0000-0000-0000-000000000001') {
        req.response
          ..statusCode = 200
          ..write(jsonEncode({
            'equipmentUnitId': '41000000-0000-0000-0000-000000000001',
            'equipmentId': '40000000-0000-0000-0000-000000000001',
            'equipmentName': 'Leica M6 TTL 0.72x',
            'averageRating': 5.0,
            'totalReviews': 1,
            'page': 1,
            'pageSize': 20,
            'totalPages': 1,
            'items': [
              {
                'reviewId': '00000000-0000-0000-0000-000000000701',
                'equipmentUnitId': '41000000-0000-0000-0000-000000000001',
                'equipmentId': '40000000-0000-0000-0000-000000000001',
                'equipmentName': 'Leica M6 TTL 0.72x',
                'reviewerUserId': '00000000-0000-0000-0000-000000000099',
                'reviewerName': 'Lê Quang Vinh - Film Expert',
                'reviewerRole': 'EXPERT',
                'rating': 5,
                'comment': 'Màn trập vải êm, đo sáng TTL chuẩn từng 1/3 stop.',
                'isExpertReview': true,
                'createdAt': '2026-12-18T04:00:00Z',
              }
            ],
          }));
      } else if (method == 'PUT' &&
          path ==
              '/api/expert/equipment-reviews/00000000-0000-0000-0000-000000000701') {
        final body = jsonDecode(rawBody) as Map<String, dynamic>;
        req.response
          ..statusCode = 200
          ..write(jsonEncode({
            'reviewId': '00000000-0000-0000-0000-000000000701',
            'equipmentUnitId': '41000000-0000-0000-0000-000000000001',
            'equipmentId': '40000000-0000-0000-0000-000000000001',
            'equipmentName': 'Leica M6 TTL 0.72x',
            'reviewerUserId': '00000000-0000-0000-0000-000000000099',
            'reviewerName': 'Lê Quang Vinh - Film Expert',
            'rating': body['rating'],
            'comment': body['comment'],
            'createdAt': '2026-12-18T04:00:00Z',
          }));
      } else if (method == 'DELETE' &&
          path ==
              '/api/expert/equipment-reviews/00000000-0000-0000-0000-000000000701') {
        req.response.statusCode = 204;
      } else {
        req.response
          ..statusCode = 404
          ..write(jsonEncode({'message': 'Not found'}));
      }
      await req.response.close();
    });
  });

  tearDownAll(() async {
    ApiClient().baseUrl = ApiClient.defaultBaseUrl;
    ApiClient().clearToken();
    await server.close(force: true);
  });

  test('Expert profile GET, PUT, and password PUT work end-to-end', () async {
    final profile = await AccountApiService().getExpertProfile();
    expect(profile, isNotNull);
    expect(profile!.username, 'VinhExpert');
    expect(profile.expertise, contains('Zone System'));

    final updated = await AccountApiService().updateExpertProfile(
      const ExpertProfileUpdateRequestDTO(
        fullName: 'Lê Quang Vinh - Analog Master',
        username: 'VinhExpert',
        phone: '0909888777',
        location: 'Quận 3, TP. Hồ Chí Minh',
        bio: 'Hướng dẫn C-41 & B&W D-76.',
        expertise: 'C-41, E-6, B&W D-76',
      ),
    );
    expect(updated['success'], isTrue);
    expect(
      (updated['profile'] as ExpertProfileResponseDTO).expertise,
      'C-41, E-6, B&W D-76',
    );

    final pwdRes = await AccountApiService().changeExpertPassword(
      currentPassword: 'oldPassword123',
      newPassword: 'newPassword123',
    );
    expect(pwdRes['success'], isTrue);
  });

  test('Articles CRUD with free-text category and Workshop cover upload work',
      () async {
    final coverRes = await ArticleApiService().uploadCoverImage(
      XFile.fromData(utf8.encode('fake-img'), name: 'cover.jpg'),
    );
    expect(coverRes['success'], isTrue);
    expect(coverRes['coverImageUrl'], '/uploads/articles/ilford-hp5-cover.jpg');

    final created = await ArticleApiService().createArticle(
      ArticleWriteRequestDTO(
        title: 'Cẩm nang Push Ilford HP5 Plus lên ISO 1600 với D-76',
        summary: 'Kiểm soát hạt film và độ tương phản vùng tối.',
        content: 'Pha D-76 tỷ lệ 1+1 ở 20°C trong 13 phút...',
        coverImageUrl: coverRes['coverImageUrl'] as String,
        category: 'Phòng tối & Hóa chất',
        publishImmediately: true,
      ),
    );
    expect(created['success'], isTrue);
    final createdArticle = created['article'] as ArticleResponseDTO;
    expect(createdArticle.isPublished, isTrue);
    expect(createdArticle.category, 'Phòng tối & Hóa chất');

    final published = await ArticleApiService().getPublishedArticles();
    expect(published?.items.length, 1);

    final statusRes = await ArticleApiService().updateArticleStatus(
      articleId: '00000000-0000-0000-0000-000000000601',
      status: 'HIDDEN',
    );
    expect(statusRes['success'], isTrue);
    expect((statusRes['article'] as ArticleResponseDTO).status, 'HIDDEN');

    final delRes = await ArticleApiService().deleteArticle(
      '00000000-0000-0000-0000-000000000601',
    );
    expect(delRes['success'], isTrue);

    final wsCover = await WorkshopApiService().uploadWorkshopCoverImage(
      XFile.fromData(utf8.encode('fake-ws-img'), name: 'ws.jpg'),
    );
    expect(wsCover['success'], isTrue);
    expect(wsCover['coverImageUrl'], '/uploads/workshops/darkroom-workshop.jpg');
  });

  test('Expert equipment reviews CRUD and unit reviews parsing work', () async {
    final created = await ReviewApiService().createExpertEquipmentReview(
      const ExpertEquipmentReviewWriteRequestDTO(
        equipmentUnitId: '41000000-0000-0000-0000-000000000001',
        rating: 5,
        comment: 'Màn trập vải êm, đo sáng TTL chuẩn từng 1/3 stop.',
      ),
    );
    expect(created['success'], isTrue);

    final unitPage = await ReviewApiService().getEquipmentUnitReviews(
      equipmentUnitId: '41000000-0000-0000-0000-000000000001',
    );
    expect(unitPage, isNotNull);
    expect(unitPage!.equipmentName, 'Leica M6 TTL 0.72x');
    expect(unitPage.items.first.isExpertReview, isTrue);

    final updated = await ReviewApiService().updateExpertEquipmentReview(
      reviewId: '00000000-0000-0000-0000-000000000701',
      request: const ExpertEquipmentReviewUpdateRequestDTO(
        rating: 4,
        comment: 'Rangefinder sáng rõ, đã căn chỉnh lại vô cực.',
      ),
    );
    expect(updated['success'], isTrue);
    expect((updated['review'] as ExpertEquipmentReviewResponseDTO).rating, 4);

    final deleted = await ReviewApiService().deleteExpertEquipmentReview(
      '00000000-0000-0000-0000-000000000701',
    );
    expect(deleted['success'], isTrue);
  });

  test(
      'WorkshopDTO, Equipment isIncludedInSpaceRate/overrideRentalPrice, and Chemical isIncludedInSpaceRate parse cleanly',
      () {
    final ws = WorkshopResponseDTO.fromJson({
      'workshopId': '00000000-0000-0000-0000-000000000801',
      'expertUserId': '00000000-0000-0000-0000-000000000099',
      'expertName': 'Lê Quang Vinh',
      'title': 'Thực hành rọi ảnh B&W giấy Ilford Multigrade',
      'description': 'Trực tiếp sử dụng máy rọi Durst M605.',
      'category': 'Phòng tối B&W',
      'coverImageUrl': '/uploads/workshops/ilford-print.jpg',
      'startsAt': '2027-01-20T02:00:00Z',
      'endsAt': '2027-01-20T05:00:00Z',
      'location': 'Saigon Analog Darkroom',
      'spaceId': '20000000-0000-0000-0000-000000000001',
      'spaceName': 'Saigon Analog Darkroom',
      'spaceType': 'DARKROOM',
      'capacity': 8,
      'registeredCount': 2,
      'remainingSpots': 6,
      'status': 'SCHEDULED',
      'createdAt': '2026-12-18T00:00:00Z',
    });
    expect(ws.category, 'Phòng tối B&W');
    expect(ws.spaceName, 'Saigon Analog Darkroom');

    final writePayload = WorkshopWriteRequestDTO(
      title: 'Thực hành rọi ảnh B&W giấy Ilford Multigrade',
      description: 'Trực tiếp sử dụng máy rọi Durst M605.',
      category: 'Phòng tối B&W',
      startsAt: DateTime.utc(2027, 1, 20, 2),
      endsAt: DateTime.utc(2027, 1, 20, 5),
      location: 'Saigon Analog Darkroom',
      capacity: 8,
    ).toJson();
    expect(writePayload.containsKey('price'), isFalse);

    final includedEq = PhotographerEquipmentResponseDTO.fromJson({
      'equipmentId': '40000000-0000-0000-0000-000000000010',
      'equipmentUnitId': '41000000-0000-0000-0000-000000000010',
      'spaceId': '20000000-0000-0000-0000-000000000001',
      'spaceType': 'DARKROOM',
      'equipmentType': 'ENLARGER',
      'name': 'Durst M605 Color Enlarger',
      'category': 'Máy rọi phòng tối',
      'rentalPrice': 180000,
      'isIncludedInSpaceRate': true,
    });
    expect(includedEq.isIncludedInSpaceRate, isTrue);
    expect(includedEq.effectiveHourlyPrice, 0.0);
    final includedItem = BookingItem.fromEquipmentDto(
      includedEq,
      spaceName: 'Saigon Analog Darkroom',
    );
    expect(includedItem.isIncludedInSpaceRate, isTrue);
    expect(includedItem.pricePerHour, 0.0);

    final overriddenEq = PhotographerEquipmentResponseDTO.fromJson({
      'equipmentId': '40000000-0000-0000-0000-000000000011',
      'equipmentUnitId': '41000000-0000-0000-0000-000000000011',
      'spaceId': '20000000-0000-0000-0000-000000000001',
      'spaceType': 'STUDIO',
      'equipmentType': 'CAMERA',
      'name': 'Hasselblad 500C/M + Planar 80mm f/2.8',
      'category': 'Medium Format 120',
      'rentalPrice': 350000,
      'isIncludedInSpaceRate': false,
      'overrideRentalPrice': 220000,
    });
    expect(overriddenEq.isIncludedInSpaceRate, isFalse);
    expect(overriddenEq.overrideRentalPrice, 220000);
    expect(overriddenEq.effectiveHourlyPrice, 220000);

    final includedChem = PhotographerAvailableChemicalResponseDTO.fromJson({
      'chemicalId': '50000000-0000-0000-0000-000000000001',
      'darkroomId': '20000000-0000-0000-0000-000000000001',
      'name': 'Ilford Ilfostop Stop Bath',
      'chemicalType': 'STOP_BATH',
      'brand': 'Ilford',
      'stockQuantity': 2000,
      'stockUnit': 'ml',
      'unitSellingPrice': 0,
      'isIncludedInSpaceRate': true,
    });
    expect(includedChem.isIncludedInSpaceRate, isTrue);
    expect(includedChem.effectiveUnitPrice, 0.0);

    final detailChem = DarkroomChemicalResponseDTO.fromJson({
      'chemicalId': '50000000-0000-0000-0000-000000000001',
      'darkroomId': '20000000-0000-0000-0000-000000000001',
      'name': 'Ilford Ilfostop Stop Bath',
      'chemicalType': 'STOP_BATH',
      'brand': 'Ilford',
      'stockQuantity': 2000,
      'stockUnit': 'ml',
      'unitSellingPrice': 45000,
      'isIncludedInSpaceRate': true,
    });
    expect(detailChem.isIncludedInSpaceRate, isTrue);
    expect(detailChem.effectiveUnitPrice, 0.0);
  });
}
