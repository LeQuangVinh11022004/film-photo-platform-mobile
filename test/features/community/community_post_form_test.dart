import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:film_photography_platform/core/network/api_client.dart';
import 'package:film_photography_platform/features/community/services/community_post_api_service.dart';
import 'package:film_photography_platform/features/community/widgets/community_post_form_sheet.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker/image_picker.dart';

void main() {
  late HttpServer server;
  late String originalBaseUrl;
  HttpOverrides? originalHttpOverrides;
  late Directory tempDir;
  late File tempFile1;
  late File tempFile2;

  var uploadCounter = 0;
  Map<String, dynamic>? capturedCreateBody;
  late Completer<void> createCompleted;

  setUpAll(() async {
    originalHttpOverrides = HttpOverrides.current;
    HttpOverrides.global = null;

    tempDir = await Directory.systemTemp.createTemp('community_post_form_test');
    tempFile1 = File('${tempDir.path}/photo1.jpg')..writeAsBytesSync([1, 2, 3, 4]);
    tempFile2 = File('${tempDir.path}/photo2.jpg')..writeAsBytesSync([5, 6, 7, 8]);

    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    originalBaseUrl = ApiClient().baseUrl;
    ApiClient().baseUrl = 'http://127.0.0.1:${server.port}';

    server.listen((request) async {
      final bytes = await request.fold<List<int>>(<int>[], (a, b) => a..addAll(b));
      final raw = utf8.decode(bytes, allowMalformed: true);
      request.response.headers.contentType = ContentType.json;

      if (request.uri.path == '/api/community/posts/images/upload' &&
          request.method == 'POST') {
        uploadCounter++;
        request.response.statusCode = 201;
        request.response.write(jsonEncode({
          'imageUrl': 'https://cdn.example.test/photo_$uploadCounter.jpg',
        }));
      } else if (request.uri.path == '/api/community/posts' &&
          request.method == 'POST') {
        capturedCreateBody = jsonDecode(raw) as Map<String, dynamic>;
        request.response.statusCode = 201;
        request.response.write(jsonEncode({
          'postId': '3fa85f64-5717-4562-b3fc-2c963f66afa6',
          'userId': 'user-1',
          'authorName': 'Test User',
          'authorRole': 'PHOTOGRAPHER',
          'title': capturedCreateBody!['title'],
          'content': capturedCreateBody!['content'],
          'category': capturedCreateBody!['category'],
          'status': 'PUBLISHED',
          'createdAt': '2026-11-30T08:36:25.032Z',
          'likeCount': 0,
          'commentCount': 0,
          'isLiked': false,
          'images': capturedCreateBody!['images'],
        }));
      } else {
        request.response.statusCode = 404;
        request.response.write(jsonEncode({'message': 'Not found'}));
      }
      await request.response.close();
      if (request.uri.path == '/api/community/posts' &&
          request.method == 'POST' &&
          !createCompleted.isCompleted) {
        createCompleted.complete();
      }
    });
  });

  setUp(() {
    HttpOverrides.global = null;
    uploadCounter = 0;
    capturedCreateBody = null;
    createCompleted = Completer<void>();
  });

  tearDownAll(() async {
    ApiClient().baseUrl = originalBaseUrl;
    HttpOverrides.global = originalHttpOverrides;
    await server.close(force: true);
    PaintingBinding.instance.imageCache.clear();
    if (tempDir.existsSync()) {
      try {
        await tempDir.delete(recursive: true);
      } on FileSystemException {
        // Ignore transient Windows file handle lock from Image.file decoder.
      }
    }
  });

  testWidgets('full-screen post form uploads multiple selected images and creates post',
      (tester) async {
    final formResult = Completer<String?>();

    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: ElevatedButton(
              onPressed: () async {
                final title = await showCommunityPostFormSheet(
                  context: context,
                  apiService: CommunityPostApiService(),
                  pickMultiImages: () async => [
                    XFile(tempFile1.path),
                    XFile(tempFile2.path),
                  ],
                );
                if (!formResult.isCompleted) {
                  formResult.complete(title);
                }
              },
              child: const Text('Open Form'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Open Form'));
    await tester.pumpAndSettle();

    // Full-screen Scaffold with AppBar title
    expect(find.text('Đăng Bài Chia Sẻ Cộng Đồng'), findsOneWidget);
    expect(find.text('Ảnh đính kèm (0/10)'), findsOneWidget);

    await tester.enterText(
      find.widgetWithText(TextField, 'Tiêu đề bài đăng'),
      'Bộ ảnh Kodak Gold 200',
    );
    await tester.enterText(
      find.widgetWithText(TextField, 'Nội dung chia sẻ cùng cộng đồng...'),
      'Chia sẻ cuộn film đầu tiên chụp bằng máy 35mm.',
    );

    // Pick multiple images
    await tester.ensureVisible(find.text('Chọn nhiều ảnh từ thư viện'));
    await tester.tap(find.text('Chọn nhiều ảnh từ thư viện'));
    await tester.pumpAndSettle();

    expect(find.text('Ảnh đính kèm (2/10)'), findsOneWidget);
    expect(find.text('Ảnh #1'), findsOneWidget);
    expect(find.text('Ảnh #2'), findsOneWidget);

    // Add caption for image #1
    await tester.enterText(
      find.widgetWithText(TextField, 'Chú thích ảnh #1 (tùy chọn)'),
      'Góc phố sáng sớm',
    );

    // Submit via pinned bottom button
    await tester.runAsync(() async {
      HttpOverrides.global = null;
      await tester.tap(find.text('Đăng Bài Ngay'));
      await createCompleted.future.timeout(const Duration(seconds: 10));
      await Future<void>.delayed(const Duration(milliseconds: 50));
    });
    await tester.pumpAndSettle();
    final returnedTitle = await formResult.future.timeout(
      const Duration(seconds: 2),
    );

    expect(uploadCounter, 2);
    expect(returnedTitle, 'Bộ ảnh Kodak Gold 200');
    expect(capturedCreateBody, isNotNull);
    expect(capturedCreateBody!['title'], 'Bộ ảnh Kodak Gold 200');
    expect(
      capturedCreateBody!['content'],
      'Chia sẻ cuộn film đầu tiên chụp bằng máy 35mm.',
    );
    final images = capturedCreateBody!['images'] as List<dynamic>;
    expect(images.length, 2);
    expect(images[0]['imageUrl'], 'https://cdn.example.test/photo_1.jpg');
    expect(images[0]['caption'], 'Góc phố sáng sớm');
    expect(images[0]['displayOrder'], 0);
    expect(images[1]['imageUrl'], 'https://cdn.example.test/photo_2.jpg');
    expect(images[1]['caption'], 'Bộ ảnh Kodak Gold 200');
    expect(images[1]['displayOrder'], 1);
  });
}
