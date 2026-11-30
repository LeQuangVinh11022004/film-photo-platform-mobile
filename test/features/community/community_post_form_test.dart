import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:film_photography_platform/core/network/api_client.dart';
import 'package:film_photography_platform/core/utils/image_upload_converter.dart';
import 'package:film_photography_platform/features/community/services/community_post_api_service.dart';
import 'package:film_photography_platform/features/community/widgets/community_post_form_sheet.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker/image_picker.dart';

// Real minimal 1x1 valid PNG
final Uint8List _validPngBytes = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg==',
);

// Real minimal 1x1 valid GIF89a (NOT in jpg/webp/png — must be converted to PNG)
final Uint8List _validGifBytes = base64Decode(
  'R0lGODlhAQABAIAAAAAAAP///yH5BAEAAAAALAAAAAABAAEAAAIBRAA7',
);

// Real minimal 1x1 valid 24-bit BMP (NOT in jpg/webp/png — must be converted to PNG)
final Uint8List _validBmpBytes = Uint8List.fromList([
  0x42, 0x4D, // 'BM'
  0x3A, 0x00, 0x00, 0x00, // file size: 58 bytes
  0x00, 0x00, 0x00, 0x00, // reserved
  0x36, 0x00, 0x00, 0x00, // pixel data offset: 54
  0x28, 0x00, 0x00, 0x00, // DIB header size: 40
  0x01, 0x00, 0x00, 0x00, // width: 1
  0x01, 0x00, 0x00, 0x00, // height: 1
  0x01, 0x00, // planes: 1
  0x18, 0x00, // bpp: 24
  0x00, 0x00, 0x00, 0x00, // compression: BI_RGB
  0x04, 0x00, 0x00, 0x00, // image size: 4 bytes (padded row)
  0x13, 0x0B, 0x00, 0x00, // x ppm
  0x13, 0x0B, 0x00, 0x00, // y ppm
  0x00, 0x00, 0x00, 0x00, // colors used
  0x00, 0x00, 0x00, 0x00, // important colors
  0x00, 0x00, 0xFF, 0x00, // 1 red pixel (BGR + pad)
]);

// Valid JPEG header bytes
final Uint8List _validJpegHeaderBytes = Uint8List.fromList([
  0xFF, 0xD8, 0xFF, 0xE0, 0x00, 0x10, 0x4A, 0x46, 0x49, 0x46, 0x00, 0x01,
  0xFF, 0xD9,
]);

// Valid WEBP header bytes ("RIFF....WEBP")
final Uint8List _validWebpHeaderBytes = Uint8List.fromList([
  0x52, 0x49, 0x46, 0x46, // RIFF
  0x0C, 0x00, 0x00, 0x00, // chunk size
  0x57, 0x45, 0x42, 0x50, // WEBP
  0x56, 0x50, 0x38, 0x20, // VP8
]);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('ImageUploadConverter', () {
    test('keeps valid jpg/png/webp bytes and normalizes extension & MIME type',
        () async {
      final jpegPrepared = await ImageUploadConverter.prepareForUpload(
        XFile.fromData(
          _validJpegHeaderBytes,
          name: 'film_roll.jpeg',
          path: 'film_roll.jpeg',
        ),
      );
      expect(jpegPrepared.wasConverted, isFalse);
      expect(jpegPrepared.format, SupportedUploadImageFormat.jpg);
      expect(jpegPrepared.filename, 'film_roll.jpg');
      expect(jpegPrepared.mimeType, 'image/jpeg');

      final pngPrepared = await ImageUploadConverter.prepareForUpload(
        XFile.fromData(
          _validPngBytes,
          name: 'scan.PNG',
          path: 'scan.PNG',
        ),
      );
      expect(pngPrepared.wasConverted, isFalse);
      expect(pngPrepared.format, SupportedUploadImageFormat.png);
      expect(pngPrepared.filename, 'scan.png');
      expect(pngPrepared.mimeType, 'image/png');

      final webpPrepared = await ImageUploadConverter.prepareForUpload(
        XFile.fromData(
          _validWebpHeaderBytes,
          name: 'shot.webp',
          path: 'shot.webp',
        ),
      );
      expect(webpPrepared.wasConverted, isFalse);
      expect(webpPrepared.format, SupportedUploadImageFormat.webp);
      expect(webpPrepared.filename, 'shot.webp');
      expect(webpPrepared.mimeType, 'image/webp');
    });

    test('converts non-jpg/png/webp images (GIF, BMP) into valid PNG',
        () async {
      final gifPrepared = await ImageUploadConverter.prepareForUpload(
        XFile.fromData(
          _validGifBytes,
          name: 'animation.gif',
          path: 'animation.gif',
        ),
      );
      expect(gifPrepared.wasConverted, isTrue);
      expect(gifPrepared.format, SupportedUploadImageFormat.png);
      expect(gifPrepared.filename, 'animation.png');
      expect(gifPrepared.mimeType, 'image/png');
      expect(
        ImageUploadConverter.detectFormatFromBytes(gifPrepared.bytes),
        SupportedUploadImageFormat.png,
      );

      final bmpPrepared = await ImageUploadConverter.prepareForUpload(
        XFile.fromData(
          _validBmpBytes,
          name: 'legacy_scan.bmp',
          path: 'legacy_scan.bmp',
        ),
      );
      expect(bmpPrepared.wasConverted, isTrue);
      expect(bmpPrepared.format, SupportedUploadImageFormat.png);
      expect(bmpPrepared.filename, 'legacy_scan.png');
      expect(bmpPrepared.mimeType, 'image/png');
      expect(
        ImageUploadConverter.detectFormatFromBytes(bmpPrepared.bytes),
        SupportedUploadImageFormat.png,
      );
    });

    test('throws FormatException for unreadable or empty files', () async {
      await expectLater(
        ImageUploadConverter.prepareForUpload(
          XFile.fromData(Uint8List(0), name: 'empty.heic', path: 'empty.heic'),
        ),
        throwsA(isA<FormatException>()),
      );

      await expectLater(
        ImageUploadConverter.prepareForUpload(
          XFile.fromData(
            Uint8List.fromList([1, 2, 3, 4]),
            name: 'corrupt.heic',
            path: 'corrupt.heic',
          ),
        ),
        throwsA(isA<FormatException>()),
      );
    });
  });

  group('CommunityPostFormScreen upload & creation', () {
    late HttpServer server;
    late String originalBaseUrl;
    HttpOverrides? originalHttpOverrides;
    late Directory tempDir;
    late File tempFile1;
    late File tempFile2;

    var uploadCounter = 0;
    final uploadedMultipartPayloads = <String>[];
    Map<String, dynamic>? capturedCreateBody;
    late Completer<void> createCompleted;

    setUpAll(() async {
      originalHttpOverrides = HttpOverrides.current;
      HttpOverrides.global = null;

      tempDir =
          await Directory.systemTemp.createTemp('community_post_form_test');
      // Photo 1: valid PNG
      tempFile1 = File('${tempDir.path}/photo1.png')
        ..writeAsBytesSync(_validPngBytes);
      // Photo 2: valid GIF (unsupported by API -> must be auto-converted to PNG)
      tempFile2 = File('${tempDir.path}/photo2.gif')
        ..writeAsBytesSync(_validGifBytes);

      server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      originalBaseUrl = ApiClient().baseUrl;
      ApiClient().baseUrl = 'http://127.0.0.1:${server.port}';

      server.listen((request) async {
        final bytes =
            await request.fold<List<int>>(<int>[], (a, b) => a..addAll(b));
        final raw = utf8.decode(bytes, allowMalformed: true);
        request.response.headers.contentType = ContentType.json;

        if (request.uri.path == '/api/community/posts/images/upload' &&
            request.method == 'POST') {
          uploadCounter++;
          uploadedMultipartPayloads.add(raw);
          request.response.statusCode = 201;
          request.response.write(jsonEncode({
            'imageUrl': 'https://cdn.example.test/photo_$uploadCounter.png',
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
      uploadedMultipartPayloads.clear();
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

    testWidgets(
        'full-screen post form converts unsupported images and uploads multiple images',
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

      // Pick multiple images (1 PNG + 1 GIF)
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
      // Verify upload #1 sent photo1.png with image/png
      expect(uploadedMultipartPayloads[0], contains('filename="photo1.png"'));
      expect(uploadedMultipartPayloads[0], contains('content-type: image/png'));
      // Verify upload #2 converted photo2.gif -> photo2.png with image/png
      expect(uploadedMultipartPayloads[1], contains('filename="photo2.png"'));
      expect(uploadedMultipartPayloads[1], contains('content-type: image/png'));

      expect(returnedTitle, 'Bộ ảnh Kodak Gold 200');
      expect(capturedCreateBody, isNotNull);
      expect(capturedCreateBody!['title'], 'Bộ ảnh Kodak Gold 200');
      expect(
        capturedCreateBody!['content'],
        'Chia sẻ cuộn film đầu tiên chụp bằng máy 35mm.',
      );
      final images = capturedCreateBody!['images'] as List<dynamic>;
      expect(images.length, 2);
      expect(images[0]['imageUrl'], 'https://cdn.example.test/photo_1.png');
      expect(images[0]['caption'], 'Góc phố sáng sớm');
      expect(images[0]['displayOrder'], 0);
      expect(images[1]['imageUrl'], 'https://cdn.example.test/photo_2.png');
      expect(images[1]['caption'], 'Bộ ảnh Kodak Gold 200');
      expect(images[1]['displayOrder'], 1);
    });
  });
}
