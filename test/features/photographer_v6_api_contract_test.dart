import 'dart:convert';
import 'dart:io';

import 'package:film_photography_platform/core/network/api_client.dart';
import 'package:film_photography_platform/features/auth/services/auth_service.dart';
import 'package:film_photography_platform/features/booking/models/booking_api_models.dart';
import 'package:film_photography_platform/features/booking/models/booking_item.dart';
import 'package:film_photography_platform/features/booking/models/review_api_models.dart';
import 'package:film_photography_platform/features/booking/services/booking_api_service.dart';
import 'package:film_photography_platform/features/booking/services/payment_api_service.dart';
import 'package:film_photography_platform/features/booking/services/review_api_service.dart';
import 'package:film_photography_platform/features/profile/models/photo_collection.dart';
import 'package:film_photography_platform/features/profile/services/account_api_service.dart';
import 'package:film_photography_platform/features/profile/services/photo_collection_api_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  late HttpServer server;
  late String originalBaseUrl;
  final recorded = <Map<String, dynamic>>[];

  const studioId = '20000000-0000-0000-0000-000000000001';
  const studioId2 = '20000000-0000-0000-0000-000000000002';
  const darkroomId = '30000000-0000-0000-0000-000000000001';
  const reviewId = '50000000-0000-0000-0000-000000000001';
  const collectionId = '60000000-0000-0000-0000-000000000001';
  const photoId = '70000000-0000-0000-0000-000000000001';
  const packageId = '80000000-0000-0000-0000-000000000001';
  const subscriptionId = '90000000-0000-0000-0000-000000000001';

  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    originalBaseUrl = ApiClient().baseUrl;
    ApiClient().baseUrl = 'http://127.0.0.1:${server.port}';
    ApiClient().setToken('photographer-jwt');

    server.listen((req) async {
      final path = req.uri.path;
      final method = req.method;
      final rawBytes = await req.fold<List<int>>(
        <int>[],
        (acc, chunk) => acc..addAll(chunk),
      );
      final rawBody = utf8.decode(rawBytes, allowMalformed: true);
      recorded.add({
        'method': method,
        'path': path,
        'query': req.uri.query,
        'body': rawBody,
      });

      req.response.headers.contentType = ContentType.json;

      if (method == 'POST' && path == '/api/auth/google') {
        req.response.statusCode = 200;
        req.response.write(jsonEncode({
          'success': true,
          'message': 'Login successful',
          'token': 'google-jwt-token',
          'expiresAtUtc': '2030-01-01T00:00:00Z',
          'user': {
            'userId': '10000000-0000-0000-0000-000000000001',
            'fullName': 'Google Photographer',
            'username': 'google_photo',
            'email': 'google@example.test',
            'role': 'PHOTOGRAPHER',
            'status': 'ACTIVE',
          },
        }));
      } else if (method == 'GET' && path == '/api/photographer/profile') {
        req.response.statusCode = 200;
        req.response.write(jsonEncode({
          'userId': '10000000-0000-0000-0000-000000000001',
          'fullName': 'Vinh Analog',
          'username': 'vinh_analog',
          'email': 'vinh@example.test',
          'phone': '0901234567',
          'avatarUrl': 'https://cdn.example.test/vinh.jpg',
          'bio': '35mm & 120 film shooter',
          'location': 'Ho Chi Minh City',
          'status': 'ACTIVE',
          'createdAt': '2026-12-01T00:00:00Z',
        }));
      } else if (method == 'PUT' && path == '/api/photographer/profile') {
        final decoded = jsonDecode(rawBody) as Map<String, dynamic>;
        req.response.statusCode = 200;
        req.response.write(jsonEncode({
          'userId': '10000000-0000-0000-0000-000000000001',
          'fullName': decoded['fullName'],
          'username': decoded['username'],
          'email': 'vinh@example.test',
          'phone': decoded['phone'],
          'bio': decoded['bio'],
          'location': decoded['location'],
          'status': 'ACTIVE',
          'createdAt': '2026-12-01T00:00:00Z',
        }));
      } else if (method == 'PUT' &&
          path == '/api/photographer/profile/password') {
        req.response.statusCode = 204;
      } else if (method == 'DELETE' &&
          path == '/api/photographer/profile/avatar') {
        req.response.statusCode = 204;
      } else if (method == 'GET' && path == '/api/photographer/reviews') {
        req.response.statusCode = 200;
        req.response.write(jsonEncode({
          'items': [
            {
              'reviewId': reviewId,
              'bookingId': 'b-1',
              'customerUserId': 'u-1',
              'customerName': 'Vinh Analog',
              'spaceType': 'STUDIO',
              'spaceId': studioId,
              'spaceName': 'Saigon Daylight Studio',
              'rating': 5,
              'comment': 'Great natural light',
              'createdAt': '2026-12-10T08:00:00Z',
            }
          ],
          'page': 1,
          'pageSize': 20,
          'totalItems': 1,
          'totalPages': 1,
        }));
      } else if (method == 'PUT' &&
          path == '/api/photographer/reviews/$reviewId') {
        final decoded = jsonDecode(rawBody) as Map<String, dynamic>;
        req.response.statusCode = 200;
        req.response.write(jsonEncode({
          'reviewId': reviewId,
          'bookingId': 'b-1',
          'customerUserId': 'u-1',
          'customerName': 'Vinh Analog',
          'spaceType': 'STUDIO',
          'spaceId': studioId,
          'spaceName': 'Saigon Daylight Studio',
          'rating': decoded['rating'],
          'comment': decoded['comment'],
          'createdAt': '2026-12-10T08:00:00Z',
        }));
      } else if (method == 'DELETE' &&
          path == '/api/photographer/reviews/$reviewId') {
        req.response.statusCode = 204;
      } else if (method == 'GET' &&
          path == '/api/photographer/photo-collections') {
        req.response.statusCode = 200;
        req.response.write(jsonEncode({
          'items': [
            {
              'collectionId': collectionId,
              'name': 'Dalat Kodak Gold',
              'description': 'Roll #12',
              'photoCount': 1,
              'coverPhotoUrl': 'https://cdn.example.test/p1.jpg',
              'createdAt': '2026-12-12T00:00:00Z',
            }
          ],
          'page': 1,
          'pageSize': 20,
          'totalItems': 1,
          'totalPages': 1,
        }));
      } else if (method == 'POST' &&
          path == '/api/photographer/photo-collections') {
        final decoded = jsonDecode(rawBody) as Map<String, dynamic>;
        req.response.statusCode = 201;
        req.response.write(jsonEncode({
          'collectionId': collectionId,
          'name': decoded['name'],
          'description': decoded['description'],
          'photoCount': 0,
          'createdAt': '2026-12-12T00:00:00Z',
        }));
      } else if (method == 'GET' &&
          path == '/api/photographer/photo-collections/$collectionId') {
        req.response.statusCode = 200;
        req.response.write(jsonEncode({
          'collectionId': collectionId,
          'name': 'Dalat Kodak Gold',
          'description': 'Roll #12',
          'photoCount': 1,
          'createdAt': '2026-12-12T00:00:00Z',
          'photos': [
            {
              'photoId': photoId,
              'collectionId': collectionId,
              'fileUrl': 'https://cdn.example.test/p1.jpg',
              'title': 'Morning Mist',
              'description': 'f/5.6 1/250s',
              'createdAt': '2026-12-12T01:00:00Z',
            }
          ],
        }));
      } else if (method == 'PUT' &&
          path == '/api/photographer/photo-collections/$collectionId') {
        final decoded = jsonDecode(rawBody) as Map<String, dynamic>;
        req.response.statusCode = 200;
        req.response.write(jsonEncode({
          'collectionId': collectionId,
          'name': decoded['name'],
          'description': decoded['description'],
          'photoCount': 1,
          'createdAt': '2026-12-12T00:00:00Z',
          'photos': [],
        }));
      } else if (method == 'POST' &&
          path ==
              '/api/photographer/photo-collections/$collectionId/photos') {
        final decoded = jsonDecode(rawBody) as Map<String, dynamic>;
        req.response.statusCode = 201;
        req.response.write(jsonEncode({
          'photoId': photoId,
          'collectionId': collectionId,
          'fileUrl': decoded['fileUrl'],
          'title': decoded['title'],
          'description': decoded['description'],
          'createdAt': '2026-12-12T01:00:00Z',
        }));
      } else if (method == 'PUT' &&
          path ==
              '/api/photographer/photo-collections/$collectionId/photos/$photoId') {
        final decoded = jsonDecode(rawBody) as Map<String, dynamic>;
        req.response.statusCode = 200;
        req.response.write(jsonEncode({
          'photoId': photoId,
          'collectionId': collectionId,
          'fileUrl': 'https://cdn.example.test/p1.jpg',
          'title': decoded['title'],
          'description': decoded['description'],
          'createdAt': '2026-12-12T01:00:00Z',
        }));
      } else if (method == 'DELETE' &&
          path ==
              '/api/photographer/photo-collections/$collectionId/photos/$photoId') {
        req.response.statusCode = 204;
      } else if (method == 'DELETE' &&
          path == '/api/photographer/photo-collections/$collectionId') {
        req.response.statusCode = 204;
      } else if (method == 'GET' && path == '/api/photographer/payments') {
        req.response.statusCode = 200;
        req.response.write(jsonEncode({
          'items': [
            {
              'transactionId': 'tx-1',
              'orderId': 'ord-1',
              'orderType': 'BOOKING',
              'orderStatus': 'CONFIRMED',
              'transactionType': 'DEPOSIT',
              'amount': 150000,
              'paymentMethod': 'VNPAY',
              'gatewayName': 'VNPAY',
              'transactionCode': 'VNP123456',
              'status': 'SUCCESS',
              'paidAt': '2026-12-13T03:00:00Z',
              'createdAt': '2026-12-13T02:58:00Z',
            }
          ],
          'page': 1,
          'pageSize': 20,
          'totalItems': 1,
          'totalPages': 1,
        }));
      } else if (method == 'GET' && path == '/api/photographer/spaces/search') {
        req.response.statusCode = 200;
        req.response.write(jsonEncode({
          'items': [
            {
              'spaceId': studioId,
              'spaceType': 'STUDIO',
              'name': 'Saigon Daylight Studio',
              'address': '12 Nguyen Hue',
              'city': 'TP.HCM',
              'district': 'Quan 1',
              'capacity': 6,
              'hourlyRate': 320000,
              'providerUserId': 'prov-1',
              'providerName': 'Saigon Lab',
              'averageRating': 4.8,
              'reviewCount': 12,
              'isFavorited': true,
              'activeEquipmentCount': 4,
              'activeChemicalCount': 0,
              'details': {'artisticStyle': 'Vintage Daylight'},
              'images': [
                {'imageUrl': 'https://cdn.example.test/s1.jpg', 'imageType': 'MAIN'}
              ],
            }
          ],
          'page': 1,
          'pageSize': 20,
          'totalItems': 1,
          'totalPages': 1,
        }));
      } else if (method == 'GET' &&
          path == '/api/photographer/studios/$studioId') {
        req.response.statusCode = 200;
        req.response.write(jsonEncode({
          'spaceId': studioId,
          'spaceType': 'STUDIO',
          'name': 'Saigon Daylight Studio',
          'address': '12 Nguyen Hue',
          'capacity': 6,
          'hourlyRate': 320000,
          'providerUserId': 'prov-1',
          'providerName': 'Saigon Lab',
          'averageRating': 4.8,
          'reviewCount': 12,
          'isFavorited': true,
          'upcomingSlots': [
            {
              'availabilityId': 'av-1',
              'startAt': '2026-12-20T02:00:00Z',
              'endAt': '2026-12-20T04:00:00Z',
              'price': 640000,
            }
          ],
        }));
      } else if (method == 'GET' &&
          path == '/api/photographer/darkrooms/$darkroomId') {
        req.response.statusCode = 200;
        req.response.write(jsonEncode({
          'spaceId': darkroomId,
          'spaceType': 'DARKROOM',
          'name': 'C41 Darkroom Lab',
          'address': '45 Le Loi',
          'capacity': 3,
          'hourlyRate': 200000,
          'providerUserId': 'prov-1',
          'providerName': 'Saigon Lab',
          'averageRating': 4.9,
          'reviewCount': 8,
          'isFavorited': false,
          'activeChemicalCount': 5,
        }));
      } else if (method == 'GET' &&
          path == '/api/photographer/spaces/compare') {
        req.response.statusCode = 200;
        req.response.write(jsonEncode({
          'spaceType': 'STUDIO',
          'spaces': [
            {
              'spaceId': studioId,
              'spaceType': 'STUDIO',
              'name': 'Saigon Daylight Studio',
              'address': '12 Nguyen Hue',
              'capacity': 6,
              'hourlyRate': 320000,
              'providerUserId': 'prov-1',
              'providerName': 'Saigon Lab',
              'averageRating': 4.8,
              'reviewCount': 12,
            },
            {
              'spaceId': studioId2,
              'spaceType': 'STUDIO',
              'name': 'Cholon Film Loft',
              'address': '88 Tran Hung Dao',
              'capacity': 8,
              'hourlyRate': 280000,
              'providerUserId': 'prov-2',
              'providerName': 'Cholon Creative',
              'averageRating': 4.6,
              'reviewCount': 5,
            },
          ],
        }));
      } else if (method == 'GET' &&
          path == '/api/photographer/service-packages/$packageId') {
        req.response.statusCode = 200;
        req.response.write(jsonEncode({
          'packageId': packageId,
          'providerId': 'prov-1',
          'providerName': 'Saigon Lab',
          'name': 'Analog Pro Monthly',
          'price': 1500000,
          'usesPerMonth': 4,
          'validityMonths': 3,
          'items': [],
        }));
      } else if (method == 'PUT' &&
          path ==
              '/api/photographer/package-subscriptions/$subscriptionId/items') {
        req.response.statusCode = 200;
        req.response.write(jsonEncode({
          'subscriptionId': subscriptionId,
          'packageId': packageId,
          'purchaseOrderId': 'ord-pkg-1',
          'packageName': 'Analog Pro Monthly',
          'providerName': 'Saigon Lab',
          'startsAt': '2026-12-01T00:00:00Z',
          'endsAt': '2027-03-01T00:00:00Z',
          'usesPerMonth': 4,
          'usedThisPeriod': 1,
          'reservedThisPeriod': 0,
          'remainingUsesThisPeriod': 3,
          'usagePeriodStart': '2026-12-01T00:00:00Z',
          'usagePeriodEnd': '2027-01-01T00:00:00Z',
          'status': 'ACTIVE',
          'items': [],
        }));
      } else {
        req.response.statusCode = 404;
        req.response.write(jsonEncode({'message': 'Not found: $method $path'}));
      }

      await req.response.close();
    });
  });

  setUp(() {
    recorded.clear();
    ApiClient().setToken('photographer-jwt');
  });

  tearDownAll(() async {
    await AuthService().logout();
    ApiClient().baseUrl = originalBaseUrl;
    await server.close(force: true);
  });

  test('Google login, Photographer Profile, and Change Password contracts',
      () async {
    final googleLogin = await AuthService().loginWithGoogle(
      'eyJhbGciOiJSUzI1NiIsImtpZCI6IjEyMzQ1NiJ9.valid_google_id_token_payload',
    );
    expect(googleLogin.success, isTrue);
    expect(AuthService().currentUser?.role, 'PHOTOGRAPHER');

    final accountService = AccountApiService();
    final profile = await accountService.getPhotographerProfile();
    expect(profile, isNotNull);
    expect(profile!.username, 'vinh_analog');
    expect(profile.phone, '0901234567');
    expect(profile.location, 'Ho Chi Minh City');

    final updateRes = await accountService.updatePhotographerProfile(
      const PhotographerProfileUpdateRequestDTO(
        fullName: 'Vinh Film Pro',
        username: 'vinh_film_pro',
        phone: '0987654321',
        bio: 'Updated bio',
        location: 'District 1, HCMC',
      ),
    );
    expect(updateRes['success'], isTrue);
    expect(AuthService().currentUser?.username, 'vinh_film_pro');

    final pwRes = await accountService.changePhotographerPassword(
      currentPassword: 'oldPassword1',
      newPassword: 'newPassword1',
    );
    expect(pwRes['success'], isTrue);

    final delAvatar = await accountService.deleteAvatar();
    expect(delAvatar['success'], isTrue);
    expect(recorded.last['path'], '/api/photographer/profile/avatar');
  });

  test('Photographer Reviews GET/PUT/DELETE and Photo Collections CRUD',
      () async {
    final reviewService = ReviewApiService();
    final myReviews = await reviewService.getMyReviews();
    expect(myReviews?.totalCount, 1);
    expect(myReviews?.items.single.spaceName, 'Saigon Daylight Studio');

    final updatedReview = await reviewService.updateMyReview(
      reviewId: reviewId,
      request: const PhotographerReviewUpdateRequestDTO(
        rating: 4,
        comment: 'Updated comment',
      ),
    );
    expect(updatedReview['success'], isTrue);
    expect((updatedReview['review'] as SpaceReviewResponseDTO).rating, 4);

    final deletedReview = await reviewService.deleteMyReview(reviewId);
    expect(deletedReview['success'], isTrue);

    final colService = PhotoCollectionApiService();
    final cols = await colService.getMyCollections();
    expect(cols?.totalCount, 1);

    final createdCol = await colService.createCollection(
      const PhotoCollectionWriteRequestDTO(
        name: 'Saigon Street B&W',
        description: 'Ilford HP5',
      ),
    );
    expect(createdCol['success'], isTrue);

    final detailCol = await colService.getCollectionDetail(collectionId);
    expect(detailCol?.photos.single.title, 'Morning Mist');

    final updatedCol = await colService.updateCollection(
      collectionId: collectionId,
      request: const PhotoCollectionWriteRequestDTO(
        name: 'Renamed Roll',
      ),
    );
    expect(updatedCol['success'], isTrue);

    final addedPhoto = await colService.addPhoto(
      collectionId: collectionId,
      request: const PhotoAddRequestDTO(
        fileUrl: 'https://cdn.example.test/p2.jpg',
        title: 'Frame 02',
      ),
    );
    expect(addedPhoto['success'], isTrue);

    final updatedPhoto = await colService.updatePhoto(
      collectionId: collectionId,
      photoId: photoId,
      request: const PhotoUpdateRequestDTO(
        title: 'Frame 02 Edited',
        description: 'Leica M6',
      ),
    );
    expect(updatedPhoto['success'], isTrue);

    expect(
      (await colService.deletePhoto(
        collectionId: collectionId,
        photoId: photoId,
      ))['success'],
      isTrue,
    );
    expect(
      (await colService.deleteCollection(collectionId))['success'],
      isTrue,
    );
  });

  test(
      'Payments history, Spaces search/detail/compare, Package detail/customize, and Equipment multi-images',
      () async {
    final payments = await PaymentApiService().getMyPayments(
      status: 'SUCCESS',
      transactionType: 'DEPOSIT',
    );
    expect(payments?.totalCount, 1);
    expect(payments?.items.single.transactionCode, 'VNP123456');
    expect(recorded.last['query'], contains('status=SUCCESS'));
    expect(recorded.last['query'], contains('transactionType=DEPOSIT'));

    final bookingService = BookingApiService();
    final searched = await bookingService.searchSpaces(
      spaceType: 'STUDIO',
      keyword: 'Daylight',
      sortBy: 'rating_desc',
    );
    expect(searched?.items.single.averageRating, 4.8);
    expect(searched?.items.single.toBookingItem().isFavorite, isTrue);

    final studioDetail = await bookingService.getStudioDetail(studioId);
    expect(studioDetail?.upcomingSlots.length, 1);

    final darkroomDetail = await bookingService.getDarkroomDetail(darkroomId);
    expect(darkroomDetail?.activeChemicalCount, 5);

    final compared = await bookingService.compareSpaces(
      spaceType: 'STUDIO',
      ids: [studioId, studioId2],
    );
    expect(compared?.spaces.length, 2);
    expect(
      recorded.last['query'],
      'spaceType=STUDIO&ids=$studioId&ids=$studioId2',
    );

    final pkgDetail = await bookingService.getServicePackageDetail(packageId);
    expect(pkgDetail?.name, 'Analog Pro Monthly');

    final customized = await bookingService.customizePackageSubscription(
      subscriptionId: subscriptionId,
      request: const PhotographerCustomizeSubscriptionRequestDTO(
        items: [
          PhotographerCustomizeSubscriptionItemDTO(
            subscriptionItemId: 'sub-item-1',
            equipmentId: 'eq-1',
            notes: 'Prefer black body',
          ),
        ],
      ),
    );
    expect(customized['success'], isTrue);

    final eqDto = PhotographerEquipmentResponseDTO.fromJson({
      'equipmentId': 'eq-multi-1',
      'equipmentUnitId': 'unit-99',
      'spaceId': studioId,
      'spaceType': 'STUDIO',
      'equipmentType': 'CAMERA',
      'name': 'Nikon FM2n',
      'category': 'SLR 35mm',
      'images': [
        {
          'imageId': 'img-2',
          'imageUrl': 'https://cdn.example.test/eq2.jpg',
          'displayOrder': 2,
        },
        {
          'imageId': 'img-1',
          'imageUrl': 'https://cdn.example.test/eq1.jpg',
          'displayOrder': 1,
        },
      ],
      'rentalPrice': 180000,
    });
    expect(eqDto.equipmentUnitId, 'unit-99');
    expect(eqDto.allImageUrls, [
      'https://cdn.example.test/eq1.jpg',
      'https://cdn.example.test/eq2.jpg',
    ]);
    final eqBookingItem = BookingItem.fromEquipmentDto(
      eqDto,
      spaceName: 'Saigon Daylight Studio',
    );
    expect(eqBookingItem.previewImages.length, 2);
    expect(eqBookingItem.equipmentUnitId, 'unit-99');

    // Verify new unified CreativeSpace / EquipmentUnit fields
    final spaceDto = PhotographerSpaceDetailResponseDTO.fromJson({
      'spaceId': darkroomId,
      'spaceType': 'DARKROOM',
      'name': 'Saigon Unified Darkroom',
      'address': '10 Pasteur',
      'city': 'TP.HCM',
      'district': 'Quan 1',
      'floorNumber': 3,
      'hasElevator': true,
      'capacity': 4,
      'hourlyRate': 220000,
      'minBookingHours': 2,
      'securityDeposit': 500000,
      'cleaningFee': 50000,
      'providerUserId': 'prov-1',
      'providerName': 'Saigon Lab',
      'details': {
        'supportedProcesses': 'C-41, E-6, B&W',
        'supportedFilmFormats': '35mm, 120, 4x5',
        'isTotalLightTight': true,
        'safelightTypes': 'Red LED',
        'enlargerStationCount': 3,
        'hasTempControlledWater': true,
        'chemicalPolicy': 'Included standard chemistry',
        'safetyEquipment': 'Gloves, goggles, eyewash',
      },
    });
    final mappedDarkroom = spaceDto.toBookingItem();
    expect(mappedDarkroom.floorNumber, 3);
    expect(mappedDarkroom.hasElevator, isTrue);
    expect(mappedDarkroom.minBookingHours, 2);
    expect(mappedDarkroom.securityDeposit, 500000);
    expect(mappedDarkroom.cleaningFee, 50000);
    expect(mappedDarkroom.supportedFilmFormats, '35mm, 120, 4x5');
    expect(mappedDarkroom.isTotalLightTight, isTrue);
    expect(mappedDarkroom.enlargerStationCount, 3);
    expect(mappedDarkroom.hasTempControlledWater, isTrue);

    final bookedEq = BookingEquipmentResponseDTO.fromJson({
      'equipmentId': 'eq-1',
      'equipmentUnitId': 'unit-1',
      'serialNumber': 'LEICA-SN-1984',
      'name': 'Leica M6',
      'quantity': 1,
      'unitPrice': 200000,
    });
    expect(bookedEq.equipmentUnitId, 'unit-1');
    expect(bookedEq.serialNumber, 'LEICA-SN-1984');

    final createReqJson = BookingCreateRequestDTO(
      availabilityId: 'av-1',
      equipmentIds: const ['eq-1'],
    ).toJson();
    expect(createReqJson.containsKey('totalAmount'), isFalse);
    expect(createReqJson.containsKey('depositAmount'), isFalse);
  });
}
