import 'package:film_photography_platform/features/ai_tools/presentation/ai_assistant_screen.dart';
import 'package:film_photography_platform/features/ai_tools/services/ai_api_service.dart';
import 'package:film_photography_platform/features/ai_tools/services/ai_shoot_context_storage.dart';
import 'package:film_photography_platform/features/ai_tools/widgets/ai_shoot_context_sheet.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('AiShootContextStorage', () {
    test('saves, loads, renames, updates, deletes, and isolates by userId',
        () async {
      final storage = AiShootContextStorage();

      final save1 = await storage.saveNewContext(
        name: 'Chân dung chiều',
        context: const PhotographyChatContextDTO(
          subject: 'Chân dung áo dài',
          location: 'Hồ Tây',
          filmStock: 'Kodak Portra 400',
          camera: 'Canon AE-1',
          lens: '50mm f/1.8',
          experienceLevel: 'Intermediate',
          additionalEquipment: {'flash': 'Godox Lux Junior'},
        ),
        userId: 'user-1',
      );

      expect(save1.saved, isTrue);
      expect(save1.limitReached, isFalse);
      expect(save1.contexts.length, 1);
      expect(
        save1.contexts.first.context.additionalEquipment['flash'],
        'Godox Lux Junior',
      );

      await storage.saveNewContext(
        name: 'User 2 Context',
        context: const PhotographyChatContextDTO(subject: 'Street night'),
        userId: 'user-2',
      );

      final user1List = await storage.loadContexts(userId: 'user-1');
      final user2List = await storage.loadContexts(userId: 'user-2');
      expect(user1List.length, 1);
      expect(user2List.length, 1);

      final id = save1.item!.id;
      final afterRename = await storage.renameContext(
        id,
        'Áo dài hoàng hôn',
        userId: 'user-1',
      );
      expect(afterRename.first.name, 'Áo dài hoàng hôn');

      final afterUpdate = await storage.updateContext(
        id: id,
        context: const PhotographyChatContextDTO(
          subject: 'Chân dung áo dài',
          location: 'Phố cổ',
          filmStock: 'Kodak Gold 200',
          experienceLevel: 'Advanced',
        ),
        userId: 'user-1',
      );
      expect(afterUpdate.first.context.location, 'Phố cổ');
      expect(afterUpdate.first.context.filmStock, 'Kodak Gold 200');

      final afterDelete = await storage.deleteContext(id, userId: 'user-1');
      expect(afterDelete, isEmpty);
    });

    test('enforces max 10 saved contexts limit', () async {
      final storage = AiShootContextStorage();
      for (var i = 1; i <= AiShootContextStorage.maxSavedContexts; i++) {
        final res = await storage.saveNewContext(
          name: 'Context $i',
          context: PhotographyChatContextDTO(subject: 'Subject $i'),
          userId: 'user-limit',
        );
        expect(res.saved, isTrue);
        expect(res.limitReached, isFalse);
      }

      final overflow = await storage.saveNewContext(
        name: 'Context 11',
        context: const PhotographyChatContextDTO(subject: 'Subject 11'),
        userId: 'user-limit',
      );
      expect(overflow.saved, isFalse);
      expect(overflow.limitReached, isTrue);
      expect(overflow.contexts.length, AiShootContextStorage.maxSavedContexts);
    });
  });

  group('buildShotGuideSummaryMessage', () {
    test('lists entered Vietnamese fields cleanly', () {
      final message = buildShotGuideSummaryMessage(
        theme: 'Chân dung áo dài cổ điển',
        shootContext: const PhotographyChatContextDTO(
          location: 'Quán cà phê tối',
          availableLight: 'Nắng chiều qua cửa sổ',
          camera: 'Canon AE-1',
          lens: '50mm f/1.8',
          filmStock: 'Kodak Portra 400',
          experienceLevel: 'Beginner',
          additionalEquipment: {'flash': 'Godox Lux Junior'},
        ),
        isEnglish: false,
      );

      expect(message, contains('Tạo Shot Guide:'));
      expect(message, contains('• Chủ đề / Chủ thể: Chân dung áo dài cổ điển'));
      expect(message, contains('• Địa điểm: Quán cà phê tối'));
      expect(message, contains('• Ánh sáng: Nắng chiều qua cửa sổ'));
      expect(message, contains('• Máy ảnh: Canon AE-1'));
      expect(message, contains('• Ống kính: 50mm f/1.8'));
      expect(message, contains('• Cuộn film: Kodak Portra 400'));
      expect(message, contains('• Đèn flash: Godox Lux Junior'));
      expect(message, contains('• Kinh nghiệm: Mới bắt đầu'));
    });

    test('lists entered English fields and omits empty ones', () {
      final message = buildShotGuideSummaryMessage(
        theme: 'Vintage portrait',
        shootContext: const PhotographyChatContextDTO(
          location: 'Cozy cafe',
          filmStock: 'Kodak Portra 400',
          experienceLevel: 'Advanced',
        ),
        isEnglish: true,
      );

      expect(message, contains('Shot Guide:'));
      expect(message, contains('• Subject / Theme: Vintage portrait'));
      expect(message, contains('• Location: Cozy cafe'));
      expect(message, contains('• Film stock: Kodak Portra 400'));
      expect(message, contains('• Experience: Advanced'));
      expect(message.contains('Camera:'), isFalse);
    });
  });

  group('AiShootContextSheet widget', () {
    testWidgets(
      'swaps buttons, enlarges subject field, and notifies when at 10-context limit',
      (tester) async {
        final storage = AiShootContextStorage();
        for (var i = 1; i <= AiShootContextStorage.maxSavedContexts; i++) {
          await storage.saveNewContext(
            name: 'Ngữ cảnh $i',
            context: PhotographyChatContextDTO(subject: 'Chủ đề $i'),
          );
        }

        tester.view.physicalSize = const Size(430, 932);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: Builder(
                builder: (ctx) => ElevatedButton(
                  onPressed: () {
                    showAiShootContextSheet(
                      context: ctx,
                      initialContext: const PhotographyChatContextDTO(
                        subject: 'Chân dung phố cổ',
                      ),
                      storage: storage,
                    );
                  },
                  child: const Text('Open Sheet'),
                ),
              ),
            ),
          ),
        );

        await tester.tap(find.text('Open Sheet'));
        await tester.pumpAndSettle();

        // Swapped buttons: Save context is on the left, Generate Guide is on the right
        final saveBtn = find.byKey(const Key('save_context_button'));
        final guideBtn = find.byKey(const Key('generate_guide_button'));
        expect(saveBtn, findsOneWidget);
        expect(guideBtn, findsOneWidget);
        expect(
          tester.getTopLeft(saveBtn).dx,
          lessThan(tester.getTopLeft(guideBtn).dx),
        );

        // Subject field has required * indicator, helper hint, and is taller than Location field
        final subjectField = find.byKey(const Key('subject_field'));
        final locationField = find.widgetWithText(TextField, 'Địa điểm');
        expect(find.text('Chủ đề / Chủ thể *'), findsOneWidget);
        expect(find.textContaining('Gợi ý chủ đề chụp'), findsOneWidget);
        expect(
          tester.getSize(subjectField).height,
          greaterThan(tester.getSize(locationField).height),
        );

        // Equipment pills start with fields hidden; tapping a pill reveals its field
        expect(find.byKey(const Key('equipment_field_camera')), findsNothing);
        expect(find.byKey(const Key('equipment_field_flash')), findsNothing);
        await tester.tap(find.byKey(const Key('equipment_pill_camera')));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('equipment_field_camera')), findsOneWidget);

        final flashPill = find.byKey(const Key('equipment_pill_flash'));
        await tester.ensureVisible(flashPill);
        await tester.pumpAndSettle();
        await tester.tap(flashPill);
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('equipment_field_flash')), findsOneWidget);

        // Tapping the pill again removes the field
        await tester.ensureVisible(flashPill);
        await tester.pumpAndSettle();
        await tester.tap(flashPill);
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('equipment_field_flash')), findsNothing);

        // Saved contexts button displays 10/10
        expect(find.byKey(const Key('saved_contexts_button')), findsOneWidget);
        expect(find.text('Ngữ cảnh đã lưu (10/10)'), findsOneWidget);

        // Tapping disabled Save button still notifies the user
        await tester.ensureVisible(saveBtn);
        await tester.pumpAndSettle();
        await tester.tap(saveBtn);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        expect(find.textContaining('Đã đạt giới hạn 10 ngữ cảnh'), findsOneWidget);

        // Flush toastification auto-close timer
        await tester.pump(const Duration(seconds: 4));
      },
    );
  });
}
