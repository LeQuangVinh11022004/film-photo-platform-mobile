import 'package:film_photography_platform/core/widgets/fullscreen_image_viewer.dart';
import 'package:film_photography_platform/features/booking/models/booking_item.dart';
import 'package:film_photography_platform/features/booking/widgets/space_detail_sliver_app_bar.dart';
import 'package:film_photography_platform/features/community/models/community_post_api_models.dart';
import 'package:film_photography_platform/features/community/widgets/community_post_detail_sheet.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

// 1x1 transparent PNG data URL for deterministic offline rendering in tests
const _samplePngDataUrl1 =
    'data:image/png;base64,iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg==';
const _samplePngDataUrl2 =
    'data:image/png;base64,iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==';

void main() {
  testWidgets(
      'FullscreenImageViewer supports zoom in/out, swipe between images, and returns last index',
      (tester) async {
    int? closedIndex;

    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: ElevatedButton(
              onPressed: () async {
                closedIndex = await showFullscreenImageViewer(
                  context: context,
                  images: const [_samplePngDataUrl1, _samplePngDataUrl2],
                  captions: const ['Ảnh đầu tiên', 'Ảnh thứ hai'],
                  initialIndex: 0,
                );
              },
              child: const Text('Open Viewer'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Open Viewer'));
    await tester.pumpAndSettle();

    // Shows first image, counter, and caption
    expect(find.byType(FullscreenImageViewer), findsOneWidget);
    expect(find.text('1 / 2'), findsOneWidget);
    expect(find.text('Ảnh đầu tiên'), findsOneWidget);

    // Swipe left to second image
    await tester.fling(find.byType(PageView), const Offset(-300, 0), 1000);
    await tester.pumpAndSettle();

    expect(find.text('2 / 2'), findsOneWidget);
    expect(find.text('Ảnh thứ hai'), findsOneWidget);

    // Zoom in via zoom button
    await tester.tap(find.byTooltip('Phóng to'));
    await tester.pumpAndSettle();

    expect(find.text('2.5x'), findsOneWidget);

    // While zoomed in, PageView physics is locked so panning doesn't switch pages
    final pageView = tester.widget<PageView>(find.byType(PageView));
    expect(pageView.physics, isA<NeverScrollableScrollPhysics>());

    // Reset zoom
    await tester.tap(find.byTooltip('Đặt lại thu phóng'));
    await tester.pumpAndSettle();

    expect(find.byTooltip('Phóng to'), findsOneWidget);
    final unlockedPageView = tester.widget<PageView>(find.byType(PageView));
    expect(unlockedPageView.physics, isA<BouncingScrollPhysics>());

    // Close viewer and verify returned index is 1 (second image)
    await tester.tap(find.byTooltip('Đóng'));
    await tester.pumpAndSettle();

    expect(find.byType(FullscreenImageViewer), findsNothing);
    expect(closedIndex, 1);
  });

  testWidgets(
      'SpaceDetailSliverAppBar opens fullscreen gallery on tap and syncs index back',
      (tester) async {
    int currentIdx = 0;
    final item = BookingItem(
      id: 'space-1',
      name: 'Studio Film Test',
      category: BookingCategory.studio,
      location: 'Q1, TP.HCM',
      pricePerHour: 250000,
      rating: 4.8,
      imageUrl: _samplePngDataUrl1,
      description: 'Test',
      amenities: const ['Đèn'],
      previewImages: const [_samplePngDataUrl1, _samplePngDataUrl2],
    );

    await tester.pumpWidget(
      MaterialApp(
        home: StatefulBuilder(
          builder: (context, setState) => Scaffold(
            body: CustomScrollView(
              slivers: [
                SpaceDetailSliverAppBar(
                  item: item,
                  allImages: const [_samplePngDataUrl1, _samplePngDataUrl2],
                  currentImageIndex: currentIdx,
                  onImageIndexChanged: (idx) {
                    setState(() => currentIdx = idx);
                  },
                  onFavoriteToggled: (_) {},
                ),
                const SliverToBoxAdapter(child: SizedBox(height: 500)),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Tap fullscreen pill on sliver app bar
    await tester.tap(find.text('1/2'));
    await tester.pumpAndSettle();

    expect(find.byType(FullscreenImageViewer), findsOneWidget);
    expect(find.text('1 / 2'), findsOneWidget);

    // Go to next image via button
    await tester.tap(find.byTooltip('Ảnh tiếp theo'));
    await tester.pumpAndSettle();
    expect(find.text('2 / 2'), findsOneWidget);

    // Close and verify SpaceDetailSliverAppBar updated its index to 1
    await tester.tap(find.byTooltip('Đóng'));
    await tester.pumpAndSettle();

    expect(currentIdx, 1);
    expect(find.text('2/2'), findsOneWidget);
  });

  testWidgets(
      'Community post detail sheet opens fullscreen viewer at tapped image with caption',
      (tester) async {
    final post = CommunityPostResponseDTO(
      postId: 'post-1',
      userId: 'user-1',
      authorName: 'Minh Film',
      authorRole: 'PHOTOGRAPHER',
      title: 'Bộ ảnh Sài Gòn đêm',
      content: 'Chụp bằng Cinestill 800T.',
      category: 'Góc Ảnh Đẹp',
      status: 'PUBLISHED',
      createdAt: DateTime(2026, 11, 30),
      likeCount: 5,
      commentCount: 2,
      isLiked: false,
      images: const [
        CommunityPostImageResponseDTO(
          imageId: 'img-1',
          imageUrl: _samplePngDataUrl1,
          caption: 'Phố đi bộ',
          displayOrder: 0,
        ),
        CommunityPostImageResponseDTO(
          imageId: 'img-2',
          imageUrl: _samplePngDataUrl2,
          caption: 'Cầu Ba Son',
          displayOrder: 1,
        ),
      ],
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: ElevatedButton(
              onPressed: () {
                showCommunityPostDetailSheet(
                  context: context,
                  loadedCommunityPost: post,
                  isMyOwnCommPost: false,
                  onOpenComments: (_) {},
                  onEdit: (_) {},
                  onDelete: (_) {},
                );
              },
              child: const Text('Open Post Detail'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Open Post Detail'));
    await tester.pumpAndSettle();

    // Tap the second image badge (2/2)
    await tester.ensureVisible(find.text('2/2'));
    await tester.tap(find.text('2/2'));
    await tester.pumpAndSettle();

    // Fullscreen viewer opens directly at image 2 with its caption
    expect(find.byType(FullscreenImageViewer), findsOneWidget);
    expect(find.text('2 / 2'), findsOneWidget);
    expect(find.text('Cầu Ba Son'), findsOneWidget);

    // Swipe right back to image 1
    await tester.fling(find.byType(PageView), const Offset(300, 0), 1000);
    await tester.pumpAndSettle();

    expect(find.text('1 / 2'), findsOneWidget);
    expect(find.text('Phố đi bộ'), findsOneWidget);
  });

  testWidgets('FullscreenImageViewer responds to 2-finger pinch-to-zoom',
      (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: FullscreenImageViewer(
          images: [_samplePngDataUrl1, _samplePngDataUrl2],
        ),
      ),
    );
    await tester.pumpAndSettle();

    final center = tester.getCenter(find.byType(PageView));
    final pointer1 = await tester.startGesture(center - const Offset(30, 0));
    final pointer2 = await tester.startGesture(center + const Offset(30, 0));

    // Spread two fingers apart to zoom in (~2x)
    await pointer1.moveBy(const Offset(-40, 0));
    await pointer2.moveBy(const Offset(40, 0));
    await tester.pump();
    await pointer1.up();
    await pointer2.up();
    await tester.pumpAndSettle();

    expect(find.byTooltip('Đặt lại thu phóng'), findsOneWidget);
  });
}
