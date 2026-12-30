import 'dart:convert';
import 'dart:io';

import 'package:film_photography_platform/core/network/api_client.dart';
import 'package:film_photography_platform/core/utils/image_utils.dart';
import 'package:film_photography_platform/features/ai_tools/services/ai_api_service.dart';
import 'package:film_photography_platform/features/booking/models/booking_api_models.dart';
import 'package:film_photography_platform/features/booking/widgets/schedule_formatters.dart';
import 'package:film_photography_platform/features/community/models/community_post_api_models.dart';
import 'package:film_photography_platform/features/workshop/models/workshop_api_models.dart';
import 'package:film_photography_platform/features/workshop/services/workshop_api_service.dart';
import 'package:film_photography_platform/features/profile/services/account_api_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker/image_picker.dart';

void main() {
  late HttpServer server;
  final recorded = <Map<String, dynamic>>[];

  setUpAll(() async {
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    ApiClient().baseUrl = 'http://${server.address.address}:${server.port}';
    ApiClient().setToken('test-token');

    server.listen((HttpRequest req) async {
      final path = req.uri.path;
      final method = req.method;
      final rawBody = await utf8.decoder.bind(req).join();
      recorded.add({'method': method, 'path': path, 'query': req.uri.query, 'body': rawBody});

      if (method == 'GET' && path == '/api/account/me') {
        req.response
          ..statusCode = 200
          ..headers.contentType = ContentType.json
          ..write(jsonEncode({
            'userId': 'u-1',
            'fullName': 'Photographer One',
            'username': 'photographer1',
            'email': 'p1@example.com',
            'role': 'PHOTOGRAPHER',
            'avatarUrl': 'https://cdn.example.com/avatars/u-1.jpg',
            'updatedAt': '2026-11-30T00:00:00Z',
          }));
        await req.response.close();
        return;
      }

      if (method == 'POST' && path == '/api/account/me/avatar') {
        req.response
          ..statusCode = 200
          ..headers.contentType = ContentType.json
          ..write(jsonEncode({
            'userId': 'u-1',
            'fullName': 'Photographer One',
            'username': 'photographer1',
            'email': 'p1@example.com',
            'role': 'PHOTOGRAPHER',
            'avatarUrl': 'https://cdn.example.com/avatars/new.jpg',
          }));
        await req.response.close();
        return;
      }

      if (method == 'DELETE' && path == '/api/account/me/avatar') {
        req.response.statusCode = 204;
        await req.response.close();
        return;
      }

      if (method == 'GET' && path == '/api/expert/workshops') {
        req.response
          ..statusCode = 200
          ..headers.contentType = ContentType.json
          ..write(jsonEncode({
            'totalCount': 1,
            'page': 1,
            'pageSize': 20,
            'items': [
              {
                'workshopId': 'w-1',
                'expertUserId': 'e-1',
                'expertName': 'Expert One',
                'expertAvatarUrl': 'https://cdn.example.com/e1.jpg',
                'title': 'Darkroom B&W Masterclass',
                'description': 'Hands-on developing',
                'startsAt': '2026-12-05T09:00:00Z',
                'endsAt': '2026-12-05T12:00:00Z',
                'location': 'Saigon Lab',
                'capacity': 10,
                'registeredCount': 3,
                'remainingSpots': 7,
                'status': 'SCHEDULED',
                'createdAt': '2026-11-30T00:00:00Z',
              }
            ],
          }));
        await req.response.close();
        return;
      }

      if (method == 'POST' && path == '/api/expert/workshops') {
        req.response
          ..statusCode = 201
          ..headers.contentType = ContentType.json
          ..write(jsonEncode({
            'workshopId': 'w-2',
            'expertUserId': 'e-1',
            'expertName': 'Expert One',
            'title': 'Push Process 1600',
            'description': 'Push Tri-X',
            'startsAt': '2026-12-06T09:00:00Z',
            'endsAt': '2026-12-06T11:00:00Z',
            'location': 'Q3 Lab',
            'capacity': 8,
            'registeredCount': 0,
            'remainingSpots': 8,
            'status': 'SCHEDULED',
            'createdAt': '2026-11-30T00:00:00Z',
          }));
        await req.response.close();
        return;
      }

      if (method == 'PATCH' && path == '/api/expert/workshops/w-1/status') {
        req.response
          ..statusCode = 200
          ..headers.contentType = ContentType.json
          ..write(jsonEncode({
            'workshopId': 'w-1',
            'expertUserId': 'e-1',
            'expertName': 'Expert One',
            'title': 'Darkroom B&W Masterclass',
            'description': 'Hands-on developing',
            'startsAt': '2026-12-05T09:00:00Z',
            'endsAt': '2026-12-05T12:00:00Z',
            'location': 'Saigon Lab',
            'status': 'CANCELLED',
            'createdAt': '2026-11-30T00:00:00Z',
          }));
        await req.response.close();
        return;
      }

      if (method == 'GET' && path == '/api/expert/workshops/w-1/registrations') {
        req.response
          ..statusCode = 200
          ..headers.contentType = ContentType.json
          ..write(jsonEncode([
            {
              'registrationId': 'r-1',
              'photographerUserId': 'u-1',
              'photographerName': 'Photographer One',
              'photographerUsername': 'photographer1',
              'photographerAvatarUrl': 'https://cdn.example.com/u1.jpg',
              'registeredAt': '2026-11-30T01:00:00Z',
              'status': 'REGISTERED',
            }
          ]));
        await req.response.close();
        return;
      }

      if (method == 'GET' && path == '/api/photographer/workshops') {
        req.response
          ..statusCode = 200
          ..headers.contentType = ContentType.json
          ..write(jsonEncode({
            'totalCount': 1,
            'page': 1,
            'pageSize': 5,
            'items': [
              {
                'workshopId': 'w-1',
                'expertUserId': 'e-1',
                'expertName': 'Expert One',
                'title': 'Darkroom B&W Masterclass',
                'description': 'Hands-on developing',
                'startsAt': '2026-12-05T09:00:00Z',
                'endsAt': '2026-12-05T12:00:00Z',
                'location': 'Saigon Lab',
                'capacity': 10,
                'registeredCount': 3,
                'remainingSpots': 7,
                'status': 'SCHEDULED',
                'myRegistrationStatus': null,
                'createdAt': '2026-11-30T00:00:00Z',
              }
            ],
          }));
        await req.response.close();
        return;
      }

      if (method == 'POST' && path == '/api/photographer/workshops/w-1/registrations') {
        req.response
          ..statusCode = 201
          ..headers.contentType = ContentType.json
          ..write(jsonEncode({'workshopId': 'w-1', 'status': 'REGISTERED'}));
        await req.response.close();
        return;
      }

      if (method == 'DELETE' && path == '/api/photographer/workshops/w-1/registrations') {
        req.response.statusCode = 204;
        await req.response.close();
        return;
      }

      if (method == 'POST' && path == '/api/ai/photography-chat') {
        final decodedBody = jsonDecode(rawBody) as Map<String, dynamic>;
        final msg = decodedBody['message']?.toString() ?? '';
        final history = (decodedBody['history'] as List<dynamic>?) ?? const [];
        final hasInvalidHistory = history.length > 100 ||
            history.length.isOdd ||
            List.generate(history.length, (i) {
              final item = history[i] as Map<String, dynamic>;
              final expectedRole = i.isEven ? 'user' : 'assistant';
              final content = item['content']?.toString() ?? '';
              return item['role'] != expectedRole ||
                  content.isEmpty ||
                  content.length > 1200;
            }).any((bad) => bad);

        if (msg.isEmpty || msg.length > 1200 || hasInvalidHistory) {
          req.response
            ..statusCode = 400
            ..headers.contentType = ContentType.json
            ..write(jsonEncode({'message': 'Invalid photography chat payload.'}));
        } else {
          final ctx = decodedBody['context'] as Map<String, dynamic>?;
          final film = ctx?['filmStock'] ?? 'Portra 400';
          req.response
            ..statusCode = 200
            ..headers.contentType = ContentType.json
            ..write(jsonEncode({
              'reply': 'Gợi ý chụp với $film (${history.length} lượt lịch sử).',
            }));
        }
        await req.response.close();
        return;
      }

      if (method == 'POST' && path == '/api/ai/photography-guide') {
        final decodedBody = jsonDecode(rawBody) as Map<String, dynamic>;
        final themeVal = decodedBody['theme']?.toString() ?? '';
        if (themeVal.length > 200) {
          req.response
            ..statusCode = 400
            ..headers.contentType = ContentType.json
            ..write(jsonEncode({'message': 'Theme exceeds 200 characters.'}));
        } else {
          req.response
            ..statusCode = 503
            ..headers.contentType = ContentType.json
            ..write(jsonEncode({
              'message': 'Gemini free-tier request limit has been reached.',
            }));
        }
        await req.response.close();
        return;
      }

      req.response.statusCode = 404;
      await req.response.close();
    });
  });

  tearDownAll(() async {
    ApiClient().baseUrl = ApiClient.defaultBaseUrl;
    ApiClient().clearToken();
    await server.close(force: true);
  });

  test('AccountApiService supports GET /me, POST /me/avatar, DELETE /me/avatar', () async {
    final profile = await AccountApiService().getMyProfile();
    expect(profile, isNotNull);
    expect(profile!.avatarUrl, 'https://cdn.example.com/avatars/u-1.jpg');

    final uploadRes = await AccountApiService().uploadAvatar(
      XFile.fromData(utf8.encode('fake-jpg'), name: 'avatar.jpg'),
    );
    expect(uploadRes['success'], isTrue);
    expect(
      (uploadRes['profile'] as AccountProfileResponseDTO).avatarUrl,
      'https://cdn.example.com/avatars/new.jpg',
    );

    final deleteRes = await AccountApiService().deleteAvatar();
    expect(deleteRes['success'], isTrue);
  });

  test('WorkshopApiService covers Expert and Photographer endpoints', () async {
    final expertPage = await WorkshopApiService().getExpertWorkshops();
    expect(expertPage?.items.length, 1);
    expect(expertPage!.items.first.title, 'Darkroom B&W Masterclass');

    final created = await WorkshopApiService().createWorkshop(
      WorkshopWriteRequestDTO(
        title: 'Push Process 1600',
        description: 'Push Tri-X',
        startsAt: DateTime.utc(2026, 12, 6, 9),
        endsAt: DateTime.utc(2026, 12, 6, 11),
        location: 'Q3 Lab',
        capacity: 8,
      ),
    );
    expect(created['success'], isTrue);

    final statusRes = await WorkshopApiService().updateWorkshopStatus(
      workshopId: 'w-1',
      status: 'CANCELLED',
    );
    expect(statusRes['success'], isTrue);
    expect((statusRes['workshop'] as WorkshopResponseDTO).status, 'CANCELLED');

    final regs = await WorkshopApiService().getWorkshopRegistrations('w-1');
    expect(regs?.length, 1);
    expect(regs!.first.photographerUsername, 'photographer1');

    final upcoming = await WorkshopApiService().getUpcomingWorkshops(page: 1, pageSize: 5);
    expect(upcoming?.items.length, 1);

    final regRes = await WorkshopApiService().registerWorkshop('w-1');
    expect(regRes['success'], isTrue);

    final cancelRes = await WorkshopApiService().cancelWorkshopRegistration('w-1');
    expect(cancelRes['success'], isTrue);
  });

  test('Updated Community and Booking DTOs parse new backend fields cleanly', () {
    final post = CommunityPostResponseDTO.fromJson({
      'postId': 'p-1',
      'userId': 'u-1',
      'authorName': 'Expert One',
      'authorRole': 'EXPERT',
      'authorAvatarUrl': 'https://cdn.example.com/expert.jpg',
      'title': 'Film Tips',
      'content': 'Body',
      'status': 'PUBLISHED',
      'createdAt': '2026-11-30T00:00:00Z',
      'likeCount': 2,
      'commentCount': 1,
      'isLiked': true,
    });
    expect(post.authorAvatarUrl, 'https://cdn.example.com/expert.jpg');
    expect(post.toBlogPost().authorAvatar, 'https://cdn.example.com/expert.jpg');

    final comment = CommunityCommentResponseDTO.fromJson({
      'commentId': 'c-1',
      'postId': 'p-1',
      'userId': 'u-2',
      'authorName': 'Photo Two',
      'authorRole': 'PHOTOGRAPHER',
      'authorAvatarUrl': 'https://cdn.example.com/p2.jpg',
      'content': 'Nice!',
      'createdAt': '2026-11-30T00:00:00Z',
      'isMine': false,
    });
    expect(comment.authorAvatarUrl, 'https://cdn.example.com/p2.jpg');

    final booking = BookingResponseDTO.fromJson({
      'bookingId': 'b-1',
      'photographerId': 'u-1',
      'providerId': 'pr-1',
      'spaceId': 's-1',
      'bookingDate': '2026-12-01',
      'startTime': '09:00:00',
      'endTime': '11:00:00',
      'totalAmount': 350000,
      'status': 'CONFIRMED',
      'sessionStatus': 'CHECKED_IN',
      'actualDurationMinutes': 120,
      'equipmentName': 'Leica M6',
      'photographerName': 'P1',
      'providerName': 'Lab',
      'spaceName': 'Darkroom 1',
      'createdAt': '2026-11-30T00:00:00Z',
      'equipment': [],
      'chemicals': [
        {
          'chemicalId': 'ch-1',
          'name': 'Kodak D-76',
          'quantity': 1,
          'stockUnit': 'chai',
          'unitPrice': 50000,
          'lineTotal': 50000,
        }
      ],
      'segments': [
        {
          'scheduleId': 'sc-1',
          'availabilityId': 'av-1',
          'resourceType': 'STUDIO',
          'resourceId': 's-1',
          'resourceName': 'Studio A',
          'status': 'CONFIRMED',
        }
      ],
    });
    expect(booking.equipmentName, 'Leica M6');
    expect(booking.sessionStatus, 'CHECKED_IN');
    expect(booking.actualDurationMinutes, 120);
    expect(booking.chemicals.length, 1);
    expect(booking.segments.length, 1);
  });

  test('SafeNetworkImage and ScheduleHelpers handle relative paths and booking state rules', () {
    final resolved = SafeNetworkImage.resolveUrl('/uploads/avatars/u-1/a.jpg');
    expect(resolved.startsWith('http://127.0.0.1:'), isTrue);
    expect(resolved.endsWith('/uploads/avatars/u-1/a.jpg'), isTrue);
    expect(
      SafeNetworkImage.resolveAvatarProvider('/uploads/avatars/u-1/a.jpg'),
      isNotNull,
    );
    expect(SafeNetworkImage.resolveAvatarProvider('   '), isNull);

    // Ảnh chọn từ thiết bị có thể là file:// URI hoặc đường dẫn thật.
    // Cả hai phải được chuyển về cùng một đường dẫn để XFile/File đọc được.
    const pickedUri = 'file:///data/user/0/app/cache/scaled_1000000865.jpg';
    final pickedUriPath = Uri.parse(pickedUri).toFilePath();
    expect(
      SafeNetworkImage.extractLocalFilePath(pickedUri),
      pickedUriPath,
    );
    expect(
      SafeNetworkImage.extractLocalFilePath(
        '/data/user/0/app/cache/scaled_1000000865.jpg',
      ),
      '/data/user/0/app/cache/scaled_1000000865.jpg',
    );
    expect(
      SafeNetworkImage.resolveAvatarProvider(pickedUri),
      isNotNull,
    );

    final checkedInBooking = BookingResponseDTO.fromJson({
      'bookingId': 'b-checked',
      'photographerId': 'u-1',
      'providerId': 'pr-1',
      'spaceId': 'dr-1',
      'bookingDate': '2026-12-01',
      'startTime': '09:00:00',
      'endTime': '11:00:00',
      'totalAmount': 250000,
      'status': 'CONFIRMED',
      'sessionStatus': 'IN_PROGRESS',
      'checkInAt': '2026-12-01T09:05:00Z',
      'photographerName': 'P1',
      'providerName': 'Lab',
      'spaceName': 'Analog Corner',
      'createdAt': '2026-11-30T00:00:00Z',
      'equipment': [],
      'segments': [
        {
          'scheduleId': 'sc-dr',
          'availabilityId': 'av-dr',
          'resourceType': 'DARKROOM',
          'resourceId': 'dr-1',
          'resourceName': 'Analog Corner',
          'status': 'IN_PROGRESS',
        }
      ],
    });
    expect(ScheduleHelpers.canCancelBooking(checkedInBooking), isFalse);
    expect(ScheduleHelpers.resolveSpaceType(checkedInBooking, const {}), 'DARKROOM');
  });

  test('AiApiService clamps theme to 200 chars and extracts server error message', () async {
    expect(
      AiApiService.defaultRequestTimeout,
      const Duration(seconds: 125),
    );
    final longTheme = 'A' * 260;
    final res = await AiApiService().getPhotographyGuide(
      theme: longTheme,
      location: 'Saigon',
      availableLight: 'Natural',
      equipment: '35mm SLR',
      experienceLevel: 'Beginner',
    );
    expect(res['success'], isFalse);
    expect(res['statusCode'], 503);
    expect(res['message'], 'Gemini free-tier request limit has been reached.');
  });

  test('AiApiService sendPhotographyChat normalizes history, clamps lengths, and parses reply', () async {
    final rawHistory = <PhotographyChatMessageDTO>[
      // Dangling assistant at start -> should be dropped
      const PhotographyChatMessageDTO(role: 'assistant', content: 'Welcome!'),
      // 52 valid pairs (104 turns) -> should keep last 50 pairs (100 turns)
      for (int i = 1; i <= 52; i++) ...[
        PhotographyChatMessageDTO(role: 'user', content: 'Question $i ${'X' * 1250}'),
        PhotographyChatMessageDTO(role: 'assistant', content: 'Answer $i'),
      ],
      // Trailing unanswered user turn -> should be dropped
      const PhotographyChatMessageDTO(role: 'user', content: 'Failed question'),
    ];

    final chatRes = await AiApiService().sendPhotographyChat(
      message: 'Tư vấn ánh sáng cửa sổ ${'M' * 1250}',
      history: rawHistory,
      context: const PhotographyChatContextDTO(
        subject: 'Chân dung film',
        filmStock: 'Kodak Gold 200',
        experienceLevel: 'Beginner',
      ),
    );

    expect(chatRes['success'], isTrue);
    expect(chatRes['reply'], 'Gợi ý chụp với Kodak Gold 200 (100 lượt lịch sử).');
  });

  test('ScheduleHelpers handles NO_SHOW status label and eligibility rules', () {
    final noShowBooking = BookingResponseDTO.fromJson({
      'bookingId': 'b-noshow',
      'photographerId': 'u-1',
      'providerId': 'pr-1',
      'spaceId': 'st-1',
      'bookingDate': '2026-12-01',
      'startTime': '09:00:00',
      'endTime': '11:00:00',
      'totalAmount': 300000,
      'depositAmount': 90000,
      'depositStatus': 'SUCCESS',
      'status': 'NO_SHOW',
      'sessionStatus': 'CANCELLED',
      'photographerName': 'P1',
      'providerName': 'Studio A',
      'spaceName': 'Daylight Room',
      'createdAt': '2026-11-30T00:00:00Z',
      'equipment': [],
      'segments': [
        {
          'scheduleId': 'sc-ns',
          'availabilityId': 'av-ns',
          'resourceType': 'STUDIO',
          'resourceId': 'st-1',
          'resourceName': 'Daylight Room',
          'startAt': '2026-12-01T09:00:00Z',
          'endAt': '2026-12-01T11:00:00Z',
          'status': 'NO_SHOW',
        }
      ],
    });

    expect(ScheduleHelpers.statusLabel('NO_SHOW'), 'Vắng mặt');
    expect(ScheduleHelpers.canCancelBooking(noShowBooking), isFalse);
    expect(ScheduleHelpers.canReviewBooking(noShowBooking), isFalse);
    expect(ScheduleHelpers.bookingLocalDates(noShowBooking), isNotEmpty);
  });
}
